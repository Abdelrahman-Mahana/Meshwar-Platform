import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Semantic category for in-app top slide-down notification banners.
enum MashwarBannerType {
  /// Incoming chat message (emerald chat icon).
  message,

  /// General worksite / ride / parcel notification (amber bell icon).
  notification,

  /// Missed voice call alert (red missed-call icon).
  missedCall,

  /// General informational notice (teal info icon).
  info,
}

/// Immutable payload displayed by [MashwarTopNotificationHost].
class MashwarTopNotificationItem {
  const MashwarTopNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.duration,
    required this.sequence,
    this.onTap,
  });

  final String id;
  final String title;
  final String body;
  final MashwarBannerType type;
  final VoidCallback? onTap;
  final Duration duration;
  final int sequence;
}

/// Singleton controller driving [MashwarTopNotificationHost].
///
/// Deduplicates banners by [id] so the same event is never displayed twice,
/// and supports explicit dismissal or session reset on sign-out.
class MashwarTopNotificationController extends ChangeNotifier {
  MashwarTopNotificationController._();

  /// Dedicated instance constructor for isolated widget/unit tests.
  @visibleForTesting
  MashwarTopNotificationController.testable();

  static final MashwarTopNotificationController instance =
      MashwarTopNotificationController._();

  static const int _maxTrackedIds = 500;

  final Set<String> _shownIds = <String>{};
  MashwarTopNotificationItem? _current;
  int _sequence = 0;

  /// Currently active banner, or `null` when hidden.
  MashwarTopNotificationItem? get current => _current;

  /// Whether a banner is currently active.
  bool get isVisible => _current != null;

  /// Shows a top slide-down notification banner.
  ///
  /// Returns `false` if [id] is empty or has already been displayed in this
  /// session. Otherwise replaces any visible banner and returns `true`.
  bool show({
    required String id,
    required String title,
    required String body,
    MashwarBannerType type = MashwarBannerType.info,
    VoidCallback? onTap,
    Duration duration = const Duration(seconds: 4),
  }) {
    final cleanId = id.trim();
    if (cleanId.isEmpty || _shownIds.contains(cleanId)) {
      return false;
    }

    if (_shownIds.length >= _maxTrackedIds) {
      _shownIds.clear();
    }
    _shownIds.add(cleanId);
    _sequence += 1;

    _current = MashwarTopNotificationItem(
      id: cleanId,
      title: title.trim(),
      body: body.trim(),
      type: type,
      onTap: onTap,
      duration: duration,
      sequence: _sequence,
    );
    notifyListeners();
    return true;
  }

  /// Dismisses the currently visible banner, if any.
  void dismiss() {
    if (_current == null) return;
    _current = null;
    notifyListeners();
  }

  /// Clears deduplication history and hides any active banner.
  ///
  /// Useful on auth session switches / sign-out and in test tearDown.
  void reset() {
    _shownIds.clear();
    final hadCurrent = _current != null;
    _current = null;
    if (hadCurrent) {
      notifyListeners();
    }
  }
}

/// Global overlay host that renders iOS/WhatsApp-style top slide-down
/// notification banners above every screen in the app.
class MashwarTopNotificationHost extends StatefulWidget {
  const MashwarTopNotificationHost({
    super.key,
    required this.child,
    this.controller,
  });

  final Widget child;
  final MashwarTopNotificationController? controller;

  @override
  State<MashwarTopNotificationHost> createState() =>
      _MashwarTopNotificationHostState();
}

class _MashwarTopNotificationHostState extends State<MashwarTopNotificationHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  MashwarTopNotificationItem? _displayedItem;
  Timer? _autoDismissTimer;

  MashwarTopNotificationController get _controller =>
      widget.controller ?? MashwarTopNotificationController.instance;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 240),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _controller.addListener(_onControllerChanged);

    final initial = _controller.current;
    if (initial != null) {
      _presentItem(initial, notifySetState: false);
    }
  }

  @override
  void didUpdateWidget(covariant MashwarTopNotificationHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldController =
        oldWidget.controller ?? MashwarTopNotificationController.instance;
    final newController = _controller;
    if (oldController != newController) {
      oldController.removeListener(_onControllerChanged);
      newController.addListener(_onControllerChanged);
      _onControllerChanged();
    }
  }

  void _cancelAutoDismissTimer() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
  }

  void _presentItem(
    MashwarTopNotificationItem item, {
    required bool notifySetState,
  }) {
    _cancelAutoDismissTimer();
    if (notifySetState) {
      setState(() => _displayedItem = item);
    } else {
      _displayedItem = item;
    }

    _animController.value = 0.0;
    _animController.forward();

    _autoDismissTimer = Timer(item.duration, () {
      if (!mounted) return;
      if (_controller.current?.sequence == item.sequence) {
        _controller.dismiss();
      } else {
        _animateOutAndClear();
      }
    });
  }

  void _animateOutAndClear() {
    _cancelAutoDismissTimer();
    if (!mounted || _displayedItem == null) return;

    if (_animController.status == AnimationStatus.dismissed) {
      setState(() => _displayedItem = null);
      return;
    }

    final outgoingSequence = _displayedItem!.sequence;
    _animController.reverse().then((_) {
      if (!mounted) return;
      if (_controller.current == null &&
          _displayedItem?.sequence == outgoingSequence) {
        setState(() => _displayedItem = null);
      }
    });
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final next = _controller.current;
    if (next == null) {
      _animateOutAndClear();
      return;
    }
    if (_displayedItem?.sequence == next.sequence) {
      return;
    }
    _presentItem(next, notifySetState: true);
  }

  void _handleSwipedUp() {
    _cancelAutoDismissTimer();
    _animController.stop();
    _animController.value = 0.0;
    setState(() => _displayedItem = null);
    _controller.dismiss();
  }

  void _handleTap(MashwarTopNotificationItem item) {
    _cancelAutoDismissTimer();
    final callback = item.onTap;
    _controller.dismiss();
    callback?.call();
  }

  @override
  void dispose() {
    _cancelAutoDismissTimer();
    _controller.removeListener(_onControllerChanged);
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _displayedItem;
    return Stack(
      children: [
        widget.child,
        if (item != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: Dismissible(
                          key: ValueKey<String>(
                            'mashwar_top_banner_${item.id}_${item.sequence}',
                          ),
                          direction: DismissDirection.up,
                          onDismissed: (_) => _handleSwipedUp(),
                          child: _MashwarTopNotificationCard(
                            item: item,
                            onTap: () => _handleTap(item),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _BannerVisualStyle {
  const _BannerVisualStyle({
    required this.icon,
    required this.accentColor,
    required this.lightBadgeBg,
    required this.darkBadgeBg,
  });

  final IconData icon;
  final Color accentColor;
  final Color lightBadgeBg;
  final Color darkBadgeBg;

  static _BannerVisualStyle of(MashwarBannerType type) {
    switch (type) {
      case MashwarBannerType.message:
        return const _BannerVisualStyle(
          icon: Icons.chat_bubble_rounded,
          accentColor: Color(0xFF059669),
          lightBadgeBg: Color(0xFFECFDF5),
          darkBadgeBg: Color(0xFF0D3B2E),
        );
      case MashwarBannerType.notification:
        return const _BannerVisualStyle(
          icon: Icons.notifications_active_rounded,
          accentColor: Color(0xFFD97706),
          lightBadgeBg: Color(0xFFFFFBEB),
          darkBadgeBg: Color(0xFF3D2B10),
        );
      case MashwarBannerType.missedCall:
        return const _BannerVisualStyle(
          icon: Icons.phone_missed_rounded,
          accentColor: Color(0xFFDC2626),
          lightBadgeBg: Color(0xFFFEF2F2),
          darkBadgeBg: Color(0xFF3F151A),
        );
      case MashwarBannerType.info:
        return const _BannerVisualStyle(
          icon: Icons.info_rounded,
          accentColor: AppColors.teal,
          lightBadgeBg: AppColors.tealSurface,
          darkBadgeBg: Color(0xFF0F3534),
        );
    }
  }
}

class _MashwarTopNotificationCard extends StatelessWidget {
  const _MashwarTopNotificationCard({
    required this.item,
    required this.onTap,
  });

  final MashwarTopNotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final style = _BannerVisualStyle.of(item.type);

    final cardColor = isDark ? const Color(0xFF0F2133) : const Color(0xFFFFFFFF);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : style.accentColor.withValues(alpha: 0.18);
    final titleColor = isDark ? const Color(0xFFF8FAFC) : AppColors.navy;
    final bodyColor =
        isDark ? const Color(0xFFCBD5E1) : AppColors.textSecondary;
    final nowBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : style.accentColor.withValues(alpha: 0.10);
    final nowTextColor = isDark ? const Color(0xFFE2E8F0) : style.accentColor;
    final handleColor = isDark
        ? Colors.white.withValues(alpha: 0.22)
        : AppColors.navy.withValues(alpha: 0.14);

    return Container(
      key: const ValueKey<String>('mashwar_top_notification_card'),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : AppColors.navy)
                .withValues(alpha: isDark ? 0.36 : 0.13),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          if (!isDark)
            BoxShadow(
              color: style.accentColor.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Subtle colored start-edge accent (right in RTL, left in LTR)
                      Container(
                        width: 3.5,
                        height: 38,
                        decoration: BoxDecoration(
                          color: style.accentColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Circular tinted icon badge (40x40)
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isDark ? style.darkBadgeBg : style.lightBadgeBg,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: style.accentColor.withValues(alpha: 0.24),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          style.icon,
                          color: style.accentColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Title, "الآن" pill, and 2-line body preview
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: titleColor,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: nowBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'الآن',
                                    style: TextStyle(
                                      color: nowTextColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (item.body.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                item.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: bodyColor,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Subtle bottom drag handle signaling swipe-up-to-dismiss
                  Container(
                    width: 34,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: handleColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
