import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/chat_message_model.dart';
import '../../data/repositories/app_repositories.dart';
import '../../data/repositories/contracts/i_chat_repository.dart';
import '../../data/services/chat_attachment_picker.dart';
import '../../data/services/google_maps_service.dart';
import '../../services/mashwar_call_launcher.dart';
import '../../state/auth_provider.dart';
import '../../state/chat_provider.dart';
import '../../state/rides_provider.dart';
import '../../state/settings_provider.dart';
import '../escrow/service_escrow_screen.dart';

class ChatScreen extends StatefulWidget {
  final String driverName;
  final String driverCar;
  final String tripRoute;
  final String? chatId;
  final String? driverPhone;
  final String? recipientId;
  final String? contextType;
  final String? contextId;
  final bool isPeerVerified;

  const ChatScreen({
    super.key,
    this.driverName = 'جاسم الكواري',
    this.driverCar = 'تويوتا كامري، أبيض لؤلؤي (السعودية 482910)',
    this.tripRoute = 'الرياض ← الدمام',
    this.chatId,
    this.driverPhone,
    this.recipientId,
    this.contextType,
    this.contextId,
    this.isPeerVerified = false,
  });

  /// Deterministically derives a canonical conversation ID.
  ///
  /// When [recipientId] and [currentUserId] are both non-empty and no explicit
  /// [chatId] was supplied, uses [IChatRepository.canonicalConversationId] so
  /// Account A and Account B ALWAYS converge on the exact same Firestore doc ID
  /// regardless of locale or display name.
  static String resolveChatId({
    String? chatId,
    required String driverName,
    required String tripRoute,
    String? currentUserId,
    String? recipientId,
    String? contextType,
    String? contextId,
  }) {
    if (chatId != null && chatId.trim().isNotEmpty) {
      return chatId.trim();
    }
    final cleanMe = currentUserId?.trim() ?? '';
    final cleanPeer = recipientId?.trim() ?? '';
    if (cleanMe.isNotEmpty && cleanPeer.isNotEmpty) {
      return IChatRepository.canonicalConversationId(
        uidA: cleanMe,
        uidB: cleanPeer,
        contextType: contextType ?? 'direct',
        contextId: contextId ?? '',
      );
    }
    final raw = '${driverName.trim()}_${tripRoute.trim()}'.toLowerCase();
    final sanitized = raw
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[/\\?#\[\]]'), '-');
    return 'chat_${sanitized.isEmpty ? "default" : sanitized}';
  }

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static final RegExp _urlRegex = RegExp(r'https?://[^\s]+');

  // Calm Obsidian / Teal consumer chat palette
  static const Color _chatCanvasBg = Color(0xFFF4F7F9);
  static const Color _sentBubbleBg = Color(0xFF0B3B49);
  static const Color _incomingBorder = Color(0xFFE6EDF2);
  static const Color _accentTeal = Color(0xFF0D9488);
  static const Color _readTickBlue = Color(0xFF38BDF8);

  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<ChatMessageModel> _messages = <ChatMessageModel>[];
  StreamSubscription<List<ChatMessageModel>>? _messagesSub;
  bool _isLoading = true;
  bool _isSending = false;
  PickedChatAttachment? _pendingAttachment;
  String? _failedMessageText;
  String? _sendError;

  String get _effectiveChatId {
    final authUid =
        Provider.of<AuthProvider?>(context, listen: false)?.user.id.trim();
    return ChatScreen.resolveChatId(
      chatId: widget.chatId,
      driverName: widget.driverName,
      tripRoute: widget.tripRoute,
      currentUserId: authUid,
      recipientId: widget.recipientId,
      contextType: widget.contextType,
      contextId: widget.contextId,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadInitialMessages();
    _subscribeToMessages();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _markCurrentThreadRead();
    });
  }

  void _markCurrentThreadRead() {
    final authUid =
        Provider.of<AuthProvider?>(context, listen: false)?.user.id.trim() ??
            '';
    if (authUid.isEmpty) return;
    final chatProvider = Provider.of<ChatProvider?>(context, listen: false);
    if (chatProvider != null) {
      unawaited(
        chatProvider.markConversationRead(
          conversationId: _effectiveChatId,
          userId: authUid,
        ),
      );
    } else {
      unawaited(
        AppRepositories.instance.chat.markConversationRead(
          conversationId: _effectiveChatId,
          userId: authUid,
        ),
      );
    }
  }

  void _subscribeToMessages() {
    _messagesSub?.cancel();
    _messagesSub = AppRepositories.instance.chat
        .streamMessages(_effectiveChatId)
        .listen(
      (streamed) {
        if (!mounted) return;
        final hasUnreadIncoming = streamed.any(
          (m) => !_isMyMessage(m) && !m.isRead,
        );
        final previousCount = _messages.length;
        setState(() {
          _messages = List<ChatMessageModel>.from(streamed);
          _isLoading = false;
        });
        if (hasUnreadIncoming) {
          _markCurrentThreadRead();
        }
        if (streamed.length >= previousCount) {
          _scrollToBottom();
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _isLoading = false);
      },
    );
  }

  Future<void> _loadInitialMessages() async {
    try {
      final loaded = await AppRepositories.instance.chat.getMessages(
        _effectiveChatId,
        peerName: widget.driverName,
        routeContext: widget.tripRoute,
      );
      if (!mounted) return;
      setState(() {
        _messages = List<ChatMessageModel>.from(loaded);
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (target > 0) {
        _scrollController.jumpTo(target);
      }
    });
  }

  String _resolveMySenderId() {
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    final uid = auth?.user.id.trim() ?? '';
    return uid.isNotEmpty ? uid : 'usr_me_local';
  }

  String _resolveMySenderName(bool isAr) {
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    final name = auth?.user.fullName.trim() ?? '';
    if (name.length >= 2) return name;
    return isAr ? 'مستخدم مشوار' : 'Mashwar User';
  }

  bool _isMyMessage(ChatMessageModel msg) {
    if (msg.senderId == 'peer_seed' || msg.senderId.startsWith('peer_')) {
      return false;
    }
    final myId = _resolveMySenderId();
    return msg.senderId == myId || msg.senderId == 'usr_me_local';
  }

  bool _isOutgoingMessageRead(
    ChatMessageModel msg,
    DateTime? otherLastReadAt,
  ) {
    if (msg.isRead) return true;
    if (otherLastReadAt != null &&
        !otherLastReadAt.isBefore(msg.timestamp.toUtc())) {
      return true;
    }
    return false;
  }

  Future<void> _sendMessage([String? overrideText]) async {
    if (_isSending) return;
    final text = (overrideText ?? _msgController.text).trim();
    final pendingAttachment = overrideText == null ? _pendingAttachment : null;
    if (text.isEmpty && pendingAttachment == null) return;

    final isAr =
        Provider.of<SettingsProvider?>(context, listen: false)?.isArabic ??
            true;
    final senderId = _resolveMySenderId();
    final senderName = _resolveMySenderName(isAr);

    setState(() {
      _isSending = true;
      _sendError = null;
      _failedMessageText = null;
    });

    UploadedChatAttachment? uploaded;
    if (pendingAttachment != null) {
      try {
        uploaded = await ChatAttachmentPicker.instance.uploadAttachment(
          attachment: pendingAttachment,
          conversationId: _effectiveChatId,
          userId: senderId,
        );
      } on ChatAttachmentException catch (e) {
        if (!mounted) return;
        setState(() => _isSending = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(e.localized(isAr)),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      } catch (_) {
        if (!mounted) return;
        setState(() => _isSending = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذّر تجهيز المرفق للإرسال. حاول مرة أخرى.'
                  : 'Failed to prepare attachment. Please try again.',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
    }

    if (overrideText == null) {
      _msgController.clear();
    }

    try {
      final chatProvider = Provider.of<ChatProvider?>(context, listen: false);
      final saved = chatProvider != null
          ? await chatProvider.sendMessage(
              conversationId: _effectiveChatId,
              senderId: senderId,
              senderName: senderName,
              text: text,
              attachmentUrl: uploaded?.url,
              attachmentName: uploaded?.fileName,
              attachmentType: uploaded?.attachmentType,
              attachmentSizeBytes: uploaded?.sizeBytes,
              recipientId: widget.recipientId,
              recipientName: widget.driverName,
              tripRoute: widget.tripRoute,
              contextType: widget.contextType ?? 'direct',
              contextId: widget.contextId ?? '',
            )
          : await AppRepositories.instance.chat.sendMessage(
              conversationId: _effectiveChatId,
              senderId: senderId,
              senderName: senderName,
              text: text,
              attachmentUrl: uploaded?.url,
              attachmentName: uploaded?.fileName,
              attachmentType: uploaded?.attachmentType,
              attachmentSizeBytes: uploaded?.sizeBytes,
              recipientId: widget.recipientId,
              recipientName: widget.driverName,
              tripRoute: widget.tripRoute,
              contextType: widget.contextType ?? 'direct',
              contextId: widget.contextId ?? '',
            );
      if (!mounted) return;
      final alreadyInList = _messages.any((m) => m.id == saved.id);
      setState(() {
        _isSending = false;
        if (overrideText == null) {
          _pendingAttachment = null;
        }
        if (!alreadyInList) {
          _messages = List<ChatMessageModel>.from(_messages)..add(saved);
        }
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      final errMsg = isAr
          ? 'تعذّر إرسال الرسالة. تحقق من الاتصال وأعد المحاولة.'
          : 'Failed to send message. Check connection and retry.';
      setState(() {
        _isSending = false;
        _sendError = errMsg;
        _failedMessageText = text.isNotEmpty ? text : null;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(errMsg),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _handlePickImage(ImageSource source, bool isAr) async {
    try {
      final picked = await ChatAttachmentPicker.instance.pickImage(
        source: source,
      );
      if (!mounted || picked == null) return;
      if (picked.sizeBytes > ChatAttachmentPicker.maxStorageUploadBytes) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'حجم الصورة يتجاوز الحد الأقصى (15 ميجابايت).'
                  : 'Image exceeds the 15 MB maximum limit.',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
      setState(() => _pendingAttachment = picked);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تعذّر فتح معرض الصور أو الكاميرا.'
                : 'Unable to access photo library or camera.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _handlePickAnyFile(bool isAr) async {
    try {
      final picked = await ChatAttachmentPicker.instance.pickAnyFile();
      if (!mounted || picked == null) return;
      if (picked.sizeBytes > ChatAttachmentPicker.maxStorageUploadBytes) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'حجم الملف يتجاوز الحد الأقصى (15 ميجابايت).'
                  : 'File exceeds the 15 MB maximum limit.',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
      setState(() => _pendingAttachment = picked);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تعذّر اختيار الملف.' : 'Unable to pick file.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  void _showAttachmentSheet(bool isAr) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5DEE6),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isAr ? 'إرفاق صورة أو ملف' : 'Attach Photo or File',
                  style: AppTypography.title().copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'يمكنك مشاركة الصور أو الفواتير والمستندات (PDF، DOC، XLSX، TXT)'
                      : 'Share photos, receipts, or documents (PDF, DOC, XLSX, TXT)',
                  style: AppTypography.bodySecondary().copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _AttachmentOptionTile(
                        key: const ValueKey('chat_attach_photo_opt'),
                        icon: Icons.photo_library_rounded,
                        iconColor: _accentTeal,
                        bgColor: const Color(0xFFEBF7F5),
                        label: isAr ? 'صورة' : 'Photo',
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _handlePickImage(ImageSource.gallery, isAr);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _AttachmentOptionTile(
                        key: const ValueKey('chat_attach_camera_opt'),
                        icon: Icons.photo_camera_rounded,
                        iconColor: const Color(0xFF0B3B49),
                        bgColor: const Color(0xFFEAF1F6),
                        label: isAr ? 'كاميرا' : 'Camera',
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _handlePickImage(ImageSource.camera, isAr);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _AttachmentOptionTile(
                        key: const ValueKey('chat_attach_file_opt'),
                        icon: Icons.insert_drive_file_rounded,
                        iconColor: const Color(0xFFB45309),
                        bgColor: const Color(0xFFFEF3C7),
                        label: isAr ? 'ملف' : 'File',
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _handlePickAnyFile(isAr);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openAttachment(ChatMessageModel msg, bool isAr) async {
    final url = msg.attachmentUrl?.trim() ?? '';
    if (url.isEmpty) return;
    final fileName = msg.attachmentName?.trim().isNotEmpty == true
        ? msg.attachmentName!.trim()
        : (msg.isImageAttachment ? 'image.jpg' : 'attachment');
    final ok = await ChatAttachmentPicker.instance.openOrDownloadAttachment(
      url: url,
      fileName: fileName,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تعذّر فتح الملف ($fileName) على هذا الجهاز.'
                : 'Unable to open file ($fileName) on this device.',
          ),
          backgroundColor: AppColors.navy,
        ),
      );
    }
  }

  void _openImageLightbox(ChatMessageModel msg, bool isAr) {
    final url = msg.attachmentUrl?.trim() ?? '';
    if (url.isEmpty) return;
    final dataBytes = ChatAttachmentPicker.tryDecodeDataUri(url);
    final fileName = msg.attachmentName?.trim().isNotEmpty == true
        ? msg.attachmentName!.trim()
        : (isAr ? 'صورة مرفقة' : 'Attached Photo');

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (dialogCtx) {
        return Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: dataBytes != null
                        ? Image.memory(
                            dataBytes,
                            fit: BoxFit.contain,
                          )
                        : Image.network(
                            url,
                            fit: BoxFit.contain,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              );
                            },
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white70,
                              size: 48,
                            ),
                          ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: isAr ? 'إغلاق' : 'Close',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: isAr ? 'تنزيل' : 'Download',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                        ),
                        icon: const Icon(
                          Icons.download_rounded,
                          color: Colors.white,
                        ),
                        onPressed: () => _openAttachment(msg, isAr),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _extractOriginLocation(bool isAr) {
    final parts = widget.tripRoute.split(RegExp(r'\s*[←→·-]\s*'));
    for (final p in parts) {
      final clean = p.trim();
      if (clean.isNotEmpty) return clean;
    }
    return isAr ? 'الرياض' : 'Riyadh';
  }

  Future<void> _shareLocation(bool isAr) async {
    final origin = _extractOriginLocation(isAr);
    final encodedQuery = Uri.encodeComponent('$origin, Saudi Arabia');
    final mapsUrl =
        'https://www.google.com/maps/search/?api=1&query=$encodedQuery';
    final messageText = isAr
        ? 'مشاركة الموقع الحالي لنقطة الالتقاء ($origin):\n$mapsUrl'
        : 'Shared current meetup location ($origin):\n$mapsUrl';
    await _sendMessage(messageText);
  }

  String _resolveDriverPhone() {
    final explicit = widget.driverPhone?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;

    final rides = Provider.of<RidesProvider?>(context, listen: false);
    if (rides != null) {
      for (final r in rides.allRides) {
        if (r.driverName.trim() == widget.driverName.trim() &&
            r.driverPhone.trim().isNotEmpty) {
          return r.driverPhone.trim();
        }
      }
    }
    return '+966552345678';
  }

  String _resolvePeerId() {
    final explicit = widget.recipientId?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    try {
      final auth = context.read<AuthProvider>();
      final chat = context.read<ChatProvider>();
      final myUid = auth.user.id.trim();
      final chatId = _effectiveChatId;
      for (final conv in chat.conversations) {
        if (conv.id == chatId) {
          for (final pid in conv.participantIds) {
            if (pid.trim().isNotEmpty && pid.trim() != myUid) {
              return pid.trim();
            }
          }
        }
      }
    } catch (_) {}
    return '';
  }

  Future<void> _callDriver(bool isAr) async {
    final rawPhone = _resolveDriverPhone();
    final peerId = _resolvePeerId();
    await MashwarCallLauncher.callPeer(
      context,
      peerId: peerId,
      peerName: widget.driverName,
      peerPhone: rawPhone,
      contextType: widget.contextType ?? 'chat',
      contextId: widget.contextId ?? _effectiveChatId,
      tripRoute: widget.tripRoute,
      isAr: isAr,
    );
  }

  bool _isGoogleMapsUri(Uri uri) {
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    return (host.contains('google.com') && path.contains('/maps')) ||
        host.contains('maps.google.') ||
        host == 'maps.app.goo.gl';
  }

  Future<void> _openMessageUrl(String url, bool isAr) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;

    if (_isGoogleMapsUri(uri)) {
      final qp = uri.queryParameters;
      final origin = (qp['origin'] ?? qp['saddr'])?.trim();
      final destination = (qp['destination'] ?? qp['daddr'])?.trim();
      final stopover = qp['waypoints']?.trim();
      final rawQuery = (qp['query'] ?? qp['q'])?.trim();

      double? lat;
      double? lng;
      if (rawQuery != null && rawQuery.isNotEmpty) {
        final coordMatch = RegExp(
          r'^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$',
        ).firstMatch(rawQuery);
        if (coordMatch != null) {
          lat = double.tryParse(coordMatch.group(1)!);
          lng = double.tryParse(coordMatch.group(2)!);
        }
      }

      final fallbackOrigin = _extractOriginLocation(isAr);
      await openMashwarInAppMap(
        context,
        origin: origin,
        destination: destination,
        stopover: stopover,
        placeQuery: (rawQuery != null && rawQuery.isNotEmpty)
            ? rawQuery
            : (origin == null && destination == null ? fallbackOrigin : null),
        lat: lat,
        lng: lng,
        vehicleMode: MashwarMapVehicleMode.place,
        titleAr: 'الموقع المشترك في المحادثة',
        titleEn: 'Shared Chat Location',
      );
      return;
    }

    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'رابط الخريطة جاهز: $url'
                : 'Google Maps link ready: $url',
          ),
          backgroundColor: AppColors.navy,
        ),
      );
    }
  }

  String _displayMessageBody(ChatMessageModel msg, bool isAr) {
    if (!isAr && msg.id.startsWith('seed_1_')) {
      return 'Hello! I am ready to coordinate regarding (${widget.tripRoute}) on schedule.';
    }
    if (!isAr && msg.id.startsWith('seed_2_')) {
      return 'Please share your exact location when you arrive at the meetup point.';
    }
    return msg.text;
  }

  bool _isCallLogMessage(ChatMessageModel msg) {
    final t = msg.text.trim();
    return t.startsWith('📞 مكالمة صوتية') || t.startsWith('📵 مكالمة');
  }

  Widget _buildCallLogBubble({
    required ChatMessageModel msg,
    required bool isMe,
    required bool isAr,
    required String displayTime,
    required double maxWidth,
  }) {
    final raw = msg.text.trim();
    final isAnswered = raw.startsWith('📞 مكالمة صوتية');
    final isNoAnswer = raw.contains('لم يتم الرد');

    String durationText = '';
    if (isAnswered) {
      final dotIdx = raw.indexOf('·');
      if (dotIdx != -1 && dotIdx + 1 < raw.length) {
        durationText = raw.substring(dotIdx + 1).trim();
      }
    }

    final String title = isAnswered
        ? (isAr ? 'مكالمة صوتية' : 'Voice Call')
        : isNoAnswer
            ? (isAr ? 'مكالمة لم يتم الرد عليها' : 'No Answer')
            : (isAr ? 'مكالمة فائتة' : 'Missed Call');

    final String subtitle = isAnswered
        ? (durationText.isNotEmpty
            ? '$durationText · $displayTime'
            : displayTime)
        : displayTime;

    const Color answeredGreen = Color(0xFF16A34A);
    const Color answeredBg = Color(0xFFDCFCE7);
    const Color answeredBorder = Color(0xFFBBF7D0);
    const Color missedRed = Color(0xFFDC2626);
    const Color missedBg = Color(0xFFFEE2E2);
    const Color missedBorder = Color(0xFFFECACA);

    final Color accentColor = isAnswered ? answeredGreen : missedRed;
    final Color iconBgColor = isAnswered ? answeredBg : missedBg;
    final Color borderColor = isAnswered ? answeredBorder : missedBorder;
    final IconData callIcon =
        isAnswered ? Icons.call_rounded : Icons.phone_missed_rounded;

    return MashwarFadeSlideIn(
      duration: const Duration(milliseconds: 180),
      offsetY: 5,
      child: Align(
        alignment: isMe
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Container(
          key: ValueKey('chat_call_log_card_${msg.id}'),
          margin: const EdgeInsets.only(bottom: 10),
          constraints: BoxConstraints(
            maxWidth: maxWidth.clamp(220.0, 340.0),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  callIcon,
                  color: accentColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(
                        color: isAnswered ? AppColors.navy : missedRed,
                      ).copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(
                        color: AppColors.textSecondary,
                      ).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: accentColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  key: ValueKey('chat_call_log_callback_${msg.id}'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _callDriver(isAr),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.call_rounded,
                          size: 14,
                          color: accentColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isAr ? 'معاودة الاتصال' : 'Call Back',
                          style: AppTypography.label(
                            color: accentColor,
                          ).copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime ts, bool isAr) {
    final local = ts.toLocal();
    final now = DateTime.now();
    if (now.difference(local).inSeconds.abs() < 45) {
      return isAr ? 'الآن' : 'Now';
    }
    final hour24 = local.hour;
    final minute = local.minute.toString().padLeft(2, '0');
    final isPm = hour24 >= 12;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final suffix = isAr ? (isPm ? 'م' : 'ص') : (isPm ? 'PM' : 'AM');
    return '$hour12:$minute $suffix';
  }

  ({IconData icon, Color color, Color bg, String extLabel}) _fileVisualMeta(
    String? fileName,
  ) {
    final lower = (fileName ?? '').trim().toLowerCase();
    if (lower.endsWith('.pdf')) {
      return (
        icon: Icons.picture_as_pdf_rounded,
        color: const Color(0xFFDC2626),
        bg: const Color(0xFFFEE2E2),
        extLabel: 'PDF',
      );
    }
    if (lower.endsWith('.doc') || lower.endsWith('.docx')) {
      return (
        icon: Icons.description_rounded,
        color: const Color(0xFF2563EB),
        bg: const Color(0xFFDBEAFE),
        extLabel: 'DOC',
      );
    }
    if (lower.endsWith('.xls') ||
        lower.endsWith('.xlsx') ||
        lower.endsWith('.csv')) {
      return (
        icon: Icons.table_chart_rounded,
        color: const Color(0xFF059669),
        bg: const Color(0xFFD1FAE5),
        extLabel: 'XLS',
      );
    }
    if (lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp')) {
      return (
        icon: Icons.image_rounded,
        color: _accentTeal,
        bg: const Color(0xFFEBF7F5),
        extLabel: 'IMG',
      );
    }
    return (
      icon: Icons.insert_drive_file_rounded,
      color: const Color(0xFF0B3B49),
      bg: const Color(0xFFEAF1F6),
      extLabel: 'FILE',
    );
  }

  Widget _buildBubbleAttachment(
    ChatMessageModel msg,
    bool isMe,
    bool isAr,
  ) {
    if (!msg.hasAttachment) return const SizedBox.shrink();

    if (msg.isImageAttachment) {
      final dataBytes = ChatAttachmentPicker.tryDecodeDataUri(msg.attachmentUrl);
      return GestureDetector(
        key: ValueKey('msg_img_attachment_${msg.id}'),
        onTap: () => _openImageLightbox(msg, isAr),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 260,
              maxHeight: 230,
              minHeight: 110,
            ),
            child: Stack(
              alignment: AlignmentDirectional.bottomEnd,
              children: [
                dataBytes != null
                    ? Image.memory(
                        dataBytes,
                        fit: BoxFit.cover,
                        width: double.infinity,
                      )
                    : Image.network(
                        msg.attachmentUrl!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            height: 150,
                            color: isMe
                                ? Colors.white.withValues(alpha: 0.1)
                                : const Color(0xFFF1F5F9),
                            child: Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: isMe ? Colors.white70 : _accentTeal,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (_, __, ___) => Container(
                          height: 120,
                          color: isMe
                              ? Colors.white.withValues(alpha: 0.1)
                              : const Color(0xFFF1F5F9),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: isMe ? Colors.white70 : AppColors.textSecondary,
                            size: 32,
                          ),
                        ),
                      ),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.48),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.zoom_in_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final fileName = msg.attachmentName?.trim().isNotEmpty == true
        ? msg.attachmentName!.trim()
        : (isAr ? 'ملف مرفق' : 'Attached File');
    final sizeText = msg.formattedAttachmentSize;
    final meta = _fileVisualMeta(fileName);

    return InkWell(
      key: ValueKey('msg_file_attachment_${msg.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openAttachment(msg, isAr),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: isMe
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isMe
                ? Colors.white.withValues(alpha: 0.18)
                : _incomingBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isMe ? Colors.white.withValues(alpha: 0.16) : meta.bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                meta.icon,
                color: isMe ? Colors.white : meta.color,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label(
                      color: isMe ? Colors.white : AppColors.navy,
                    ).copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sizeText.isNotEmpty
                        ? '${meta.extLabel} · $sizeText'
                        : meta.extLabel,
                    style: AppTypography.label(
                      color: isMe ? Colors.white70 : AppColors.textSecondary,
                    ).copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.download_rounded,
              size: 18,
              color: isMe ? Colors.white70 : _accentTeal,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingAttachmentStrip(bool isAr) {
    final pending = _pendingAttachment;
    if (pending == null) return const SizedBox.shrink();
    final meta = _fileVisualMeta(pending.fileName);

    return Container(
      key: const ValueKey('chat_pending_attachment_strip'),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: _incomingBorder),
        ),
      ),
      child: Row(
        children: [
          if (pending.isImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                pending.bytes,
                width: 46,
                height: 46,
                fit: BoxFit.cover,
              ),
            )
          else
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: meta.bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(meta.icon, color: meta.color, size: 22),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  pending.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(color: AppColors.navy).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pending.isImage
                      ? '${isAr ? 'صورة جاهزة للإرسال' : 'Photo ready to send'} · ${pending.formattedSize}'
                      : '${meta.extLabel} · ${pending.formattedSize}',
                  style: AppTypography.label(color: AppColors.textSecondary)
                      .copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('chat_remove_attachment_btn'),
            tooltip: isAr ? 'إزالة المرفق' : 'Remove attachment',
            onPressed: _isSending
                ? null
                : () => setState(() => _pendingAttachment = null),
            icon: const Icon(
              Icons.close_rounded,
              size: 19,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _messagesSub?.cancel();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? true;
    final chatProvider = Provider.of<ChatProvider?>(context);
    final myUid = _resolveMySenderId();
    final convSummary = chatProvider?.conversationById(_effectiveChatId);
    final otherLastReadAt = convSummary?.otherParticipantLastReadAt(myUid);

    return Scaffold(
      backgroundColor: _chatCanvasBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: const BackButton(color: AppColors.navy),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _incomingBorder),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            MashwarUserAvatar(
              avatarUrl: null,
              fullName: widget.driverName,
              size: 40,
              borderWidth: 1.2,
              borderColor: _incomingBorder,
              autoCommunityPortrait: true,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.driverName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title().copyWith(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                      if (widget.isPeerVerified) ...[
                        const SizedBox(width: 6),
                        MashwarBadge(
                          type: BadgeType.verified,
                          customLabel: isAr ? 'موثق' : 'Verified',
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    widget.driverCar,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label(color: AppColors.textSecondary)
                        .copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: IconButton(
              key: const ValueKey('chat_call_btn'),
              tooltip: isAr ? 'اتصال بالسائق' : 'Call Driver',
              onPressed: () => _callDriver(isAr),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _chatCanvasBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: _incomingBorder),
                ),
                child: const Icon(
                  Icons.phone_in_talk_rounded,
                  color: AppColors.navy,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: [
                // Calm Route Context + Escrow & Share Location Header Strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(color: _incomingBorder),
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBF7F5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.route_rounded,
                              color: _accentTeal,
                              size: 14,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              widget.tripRoute,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label(color: AppColors.navy)
                                  .copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          MashwarPressable(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              Navigator.of(context).push(
                                MashwarPageRoute(
                                  builder: (_) => const ServiceEscrowScreen(),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEBF7F5),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _accentTeal.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 13,
                                    color: _accentTeal,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAr ? 'التسوية و OTP' : 'Handover OTP',
                                    style:
                                        AppTypography.label(color: _accentTeal)
                                            .copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          MashwarPressable(
                            key: const ValueKey('chat_share_location_btn'),
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => _shareLocation(isAr),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: _incomingBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.my_location_rounded,
                                    size: 13,
                                    color: AppColors.navy,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAr ? 'مشاركة الموقع' : 'Share Location',
                                    style: AppTypography.label(
                                      color: AppColors.navy,
                                    ).copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Subtle Safety Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFCFBF8),
                    border: Border(
                      bottom: BorderSide(color: _incomingBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        color: _accentTeal,
                        size: 14,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'أمان مشوار: لا تشارك بياناتك البنكية أو رمز التسليم OTP داخل المحادثة.'
                              : 'Safety notice: Never share bank cards or handover OTP codes in chat.',
                          style: AppTypography.label(
                            color: AppColors.textSecondary,
                          ).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Failed-send error banner with Retry action
                if (_sendError != null && _failedMessageText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    color: AppColors.dangerBg,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 16,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _sendError!,
                            style: AppTypography.label(color: AppColors.danger),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('chat_retry_send_btn'),
                          onPressed: () {
                            final retryText = _failedMessageText;
                            if (retryText != null) {
                              _sendMessage(retryText);
                            }
                          },
                          child: Text(
                            isAr ? 'إعادة المحاولة' : 'Retry',
                            style: AppTypography.label(color: AppColors.navy)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Messages List
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    child: _isLoading && _messages.isEmpty
                        ? const MashwarListSkeleton(
                            key: ValueKey('chat_loading_skeleton'),
                            count: 4,
                            lines: 2,
                          )
                        : _messages.isEmpty
                            ? Center(
                                key: const ValueKey('chat_empty_state'),
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 56,
                                      height: 56,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        border:
                                            Border.all(color: _incomingBorder),
                                      ),
                                      child: const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        color: _accentTeal,
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      isAr
                                          ? 'ابدأ المحادثة مع ${widget.driverName}'
                                          : 'Start chatting with ${widget.driverName}',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.title().copyWith(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isAr
                                          ? 'نسّق موعد الالتقاء أو شارك الموقع والملفات بسهولة'
                                          : 'Coordinate meetup details, location, or files seamlessly',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.bodySecondary()
                                          .copyWith(fontSize: 12.5),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final bubbleMaxWidth =
                                    (constraints.maxWidth * 0.78)
                                        .clamp(210.0, 500.0);
                                return ListView.builder(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppDimens.space16,
                                    vertical: 14,
                                  ),
                                  itemCount: _messages.length,
                                  itemBuilder: (context, index) {
                                    final msg = _messages[index];
                                    final isMe = _isMyMessage(msg);
                                    final displayTime =
                                        _formatTimestamp(msg.timestamp, isAr);

                                    if (_isCallLogMessage(msg)) {
                                      return _buildCallLogBubble(
                                        msg: msg,
                                        isMe: isMe,
                                        isAr: isAr,
                                        displayTime: displayTime,
                                        maxWidth: bubbleMaxWidth,
                                      );
                                    }

                                    final bodyText =
                                        _displayMessageBody(msg, isAr);
                                    final urlMatch = bodyText.isNotEmpty
                                        ? _urlRegex.firstMatch(bodyText)
                                        : null;
                                    final detectedUrl = urlMatch?.group(0);
                                    final isReadByPeer = isMe
                                        ? _isOutgoingMessageRead(
                                            msg,
                                            otherLastReadAt,
                                          )
                                        : false;

                                    return MashwarFadeSlideIn(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      offsetY: 5,
                                      child: Align(
                                        alignment: isMe
                                            ? AlignmentDirectional.centerEnd
                                            : AlignmentDirectional.centerStart,
                                        child: Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          constraints: BoxConstraints(
                                            maxWidth: bubbleMaxWidth,
                                          ),
                                          padding: EdgeInsets.fromLTRB(
                                            msg.hasAttachment &&
                                                    msg.isImageAttachment
                                                ? 6
                                                : 14,
                                            msg.hasAttachment &&
                                                    msg.isImageAttachment
                                                ? 6
                                                : 10,
                                            msg.hasAttachment &&
                                                    msg.isImageAttachment
                                                ? 6
                                                : 14,
                                            8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isMe
                                                ? _sentBubbleBg
                                                : Colors.white,
                                            border: isMe
                                                ? null
                                                : Border.all(
                                                    color: _incomingBorder,
                                                    width: 1.0,
                                                  ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: isMe ? 0.06 : 0.03,
                                                ),
                                                blurRadius: 8,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                            borderRadius:
                                                BorderRadiusDirectional.only(
                                              topStart:
                                                  const Radius.circular(18),
                                              topEnd: const Radius.circular(18),
                                              bottomStart: Radius.circular(
                                                isMe ? 18 : 5,
                                              ),
                                              bottomEnd: Radius.circular(
                                                isMe ? 5 : 18,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: isMe
                                                ? CrossAxisAlignment.end
                                                : CrossAxisAlignment.start,
                                            children: [
                                              if (msg.hasAttachment) ...[
                                                _buildBubbleAttachment(
                                                  msg,
                                                  isMe,
                                                  isAr,
                                                ),
                                                if (bodyText.isNotEmpty)
                                                  const SizedBox(height: 8),
                                              ],
                                              if (bodyText.isNotEmpty)
                                                Padding(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        msg.hasAttachment &&
                                                                msg.isImageAttachment
                                                            ? 8
                                                            : 0,
                                                  ),
                                                  child: Text(
                                                    bodyText,
                                                    style: AppTypography
                                                        .bodySecondary(
                                                      color: isMe
                                                          ? Colors.white
                                                          : AppColors
                                                              .textPrimary,
                                                    ).copyWith(
                                                      fontSize: 14,
                                                      height: 1.45,
                                                    ),
                                                  ),
                                                ),
                                              if (detectedUrl != null) ...[
                                                const SizedBox(height: 8),
                                                InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  onTap: () => _openMessageUrl(
                                                    detectedUrl,
                                                    isAr,
                                                  ),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 7,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isMe
                                                          ? Colors.white
                                                              .withValues(
                                                              alpha: 0.14,
                                                            )
                                                          : _chatCanvasBg,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        10,
                                                      ),
                                                      border: Border.all(
                                                        color: isMe
                                                            ? Colors.white
                                                                .withValues(
                                                                alpha: 0.22,
                                                              )
                                                            : _incomingBorder,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons.map_outlined,
                                                          size: 14,
                                                          color: isMe
                                                              ? Colors.white
                                                              : _accentTeal,
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        Flexible(
                                                          child: Text(
                                                            isAr
                                                                ? 'عرض الموقع على الخريطة داخل التطبيق'
                                                                : 'View Location In-App',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: AppTypography
                                                                .label(
                                                              color: isMe
                                                                  ? Colors.white
                                                                  : AppColors
                                                                      .navy,
                                                            ).copyWith(
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 4),
                                              Padding(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal:
                                                      msg.hasAttachment &&
                                                              msg.isImageAttachment
                                                          ? 6
                                                          : 0,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      displayTime,
                                                      style:
                                                          AppTypography.label(
                                                        color: isMe
                                                            ? Colors.white70
                                                            : AppColors
                                                                .textSecondary,
                                                      ).copyWith(
                                                        fontSize: 10.5,
                                                      ),
                                                    ),
                                                    if (isMe) ...[
                                                      const SizedBox(width: 4),
                                                      if (isReadByPeer)
                                                        Icon(
                                                          Icons
                                                              .done_all_rounded,
                                                          key: ValueKey(
                                                            'msg_tick_read_${msg.id}',
                                                          ),
                                                          size: 14,
                                                          color: _readTickBlue,
                                                        )
                                                      else
                                                        Icon(
                                                          Icons.check_rounded,
                                                          key: ValueKey(
                                                            'msg_tick_sent_${msg.id}',
                                                          ),
                                                          size: 14,
                                                          color: Colors.white70,
                                                        ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                  ),
                ),

                // Pending Attachment Preview Strip (shown before send)
                _buildPendingAttachmentStrip(isAr),

                // Modern Rounded Pill Chat Composer Bar (zero quick-reply chips!)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: _incomingBorder),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: _chatCanvasBg,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: _incomingBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              IconButton(
                                key: const ValueKey('chat_attach_btn'),
                                tooltip: isAr
                                    ? 'إرفاق صورة أو ملف'
                                    : 'Attach photo or file',
                                onPressed: _isSending
                                    ? null
                                    : () => _showAttachmentSheet(isAr),
                                icon: Icon(
                                  Icons.attach_file_rounded,
                                  color: _pendingAttachment != null
                                      ? _accentTeal
                                      : AppColors.textSecondary,
                                  size: 21,
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  key: const ValueKey('chat_message_input'),
                                  controller: _msgController,
                                  minLines: 1,
                                  maxLines: 4,
                                  inputFormatters: [
                                    LengthLimitingTextInputFormatter(2000),
                                  ],
                                  textInputAction: TextInputAction.send,
                                  style: AppTypography.body().copyWith(
                                    fontSize: 14,
                                    color: AppColors.navy,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: isAr
                                        ? 'اكتب رسالتك هنا...'
                                        : 'Type your message...',
                                    hintStyle: AppTypography.bodySecondary()
                                        .copyWith(fontSize: 13.5),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    isDense: true,
                                    contentPadding:
                                        const EdgeInsetsDirectional.only(
                                      end: 14,
                                      top: 11,
                                      bottom: 11,
                                    ),
                                  ),
                                  onSubmitted: (_) => _sendMessage(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: _accentTeal,
                        shape: const CircleBorder(),
                        elevation: 0,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: IconButton(
                            key: const ValueKey('chat_send_btn'),
                            tooltip: isAr ? 'إرسال' : 'Send',
                            onPressed: _isSending ? null : () => _sendMessage(),
                            icon: _isSending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AttachmentOptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final String label;
  final VoidCallback onTap;

  const _AttachmentOptionTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE6EDF2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label(color: AppColors.navy).copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
