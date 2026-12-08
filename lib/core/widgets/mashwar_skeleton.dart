import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'brand_logo.dart';
import 'mashwar_animations.dart';

/// Pure-Flutter animated shimmer placeholder box for MASHWAR loading states.
///
/// Uses a smooth 1400ms `Curves.easeInOut` [LinearGradient] sweep that is
/// RTL-aware via [AlignmentDirectional] and adapts automatically to
/// [Theme.of(context).brightness] (warm slate in light mode, deep slate in
/// dark mode).
///
/// Automatically pauses into a deterministic static surface in widget tests
/// (`mashwarShouldAnimateContinuous() == false`) or when platform reduced
/// motion is enabled so `pumpAndSettle()` never stalls.
class MashwarShimmerBox extends StatefulWidget {
  const MashwarShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 12,
    this.baseColor,
    this.highlightColor,
  });

  final double? width;
  final double height;
  final double borderRadius;
  final Color? baseColor;
  final Color? highlightColor;

  static const Color lightBaseColor = Color(0xFFE8EDF2);
  static const Color lightHighlightColor = Color(0xFFF5F8FA);
  static const Color darkBaseColor = Color(0xFF132234);
  static const Color darkHighlightColor = Color(0xFF1E334B);

  @override
  State<MashwarShimmerBox> createState() => _MashwarShimmerBoxState();
}

class _MashwarShimmerBoxState extends State<MashwarShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldRun = mashwarShouldAnimateContinuous() && !disableAnimations;
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = widget.baseColor ??
        (isDark
            ? MashwarShimmerBox.darkBaseColor
            : MashwarShimmerBox.lightBaseColor);
    final highlight = widget.highlightColor ??
        (isDark
            ? MashwarShimmerBox.darkHighlightColor
            : MashwarShimmerBox.lightHighlightColor);
    final radius = BorderRadius.circular(widget.borderRadius);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (!mashwarShouldAnimateContinuous() || disableAnimations) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: base,
          borderRadius: radius,
        ),
      );
    }

    return AnimatedBuilder(
      animation: _curved,
      builder: (context, _) {
        final slide = (_curved.value * 3.0) - 1.0;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: AlignmentDirectional(slide - 1.0, -0.2),
              end: AlignmentDirectional(slide + 1.0, 0.2),
              colors: [base, highlight, base],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}

/// Sleek rounded shimmer skeleton card matching MASHWAR's 18px card radius and
/// soft slate border across both light and dark themes.
class MashwarCardSkeleton extends StatelessWidget {
  const MashwarCardSkeleton({
    super.key,
    this.lines = 3,
    this.showAvatar = true,
  }) : assert(lines >= 1, 'lines must be at least 1');

  final int lines;
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF0C1A2A) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1E334B) : const Color(0xFFE2E8F0);
    final lineFractions = <double>[1.0, 0.82, 0.62, 0.74, 0.5];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showAvatar) ...[
                const MashwarShimmerBox(
                  width: 42,
                  height: 42,
                  borderRadius: 12,
                ),
                const SizedBox(width: 12),
              ],
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MashwarShimmerBox(
                      width: 156,
                      height: 15,
                      borderRadius: 8,
                    ),
                    SizedBox(height: 8),
                    MashwarShimmerBox(
                      width: 102,
                      height: 11,
                      borderRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const MashwarShimmerBox(
                width: 68,
                height: 24,
                borderRadius: 12,
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 260.0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < lines; i++) ...[
                    MashwarShimmerBox(
                      width: maxW * lineFractions[i % lineFractions.length],
                      height: i == 0 ? 13 : 11,
                      borderRadius: 6,
                    ),
                    if (i < lines - 1) const SizedBox(height: 8),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              MashwarShimmerBox(width: 96, height: 12, borderRadius: 6),
              MashwarShimmerBox(width: 72, height: 12, borderRadius: 6),
            ],
          ),
        ],
      ),
    );
  }
}

/// Vertical list of [MashwarCardSkeleton] placeholders for feed and list loading
/// states.
class MashwarListSkeleton extends StatelessWidget {
  const MashwarListSkeleton({
    super.key,
    this.count = 4,
    this.padding,
    this.lines = 3,
    this.showAvatar = true,
    this.shrinkWrap = false,
    this.physics,
  }) : assert(count >= 1, 'count must be at least 1');

  final int count;
  final EdgeInsetsGeometry? padding;
  final int lines;
  final bool showAvatar;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: shrinkWrap,
      physics: physics,
      padding: padding ?? const EdgeInsets.all(16),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => MashwarCardSkeleton(
        lines: lines,
        showAvatar: showAvatar,
      ),
    );
  }
}

/// Ultra-clean minimal branded boot hold displayed during the brief Firebase
/// Auth session hydration frame in `main.dart`.
///
/// Matches the `#061320` background and gradient of the HTML launch splash
/// (`web/index.html`) with a centered subtly pulsing [BrandLogo] and a sleek
/// shimmer progress bar — zero raw `CircularProgressIndicator` wheels.
class MashwarBootSplashView extends StatefulWidget {
  const MashwarBootSplashView({super.key});

  static const Color bootBackground = Color(0xFF061320);

  @override
  State<MashwarBootSplashView> createState() => _MashwarBootSplashViewState();
}

class _MashwarBootSplashViewState extends State<MashwarBootSplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;
  late final Animation<double> _pulseOpacity;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    final curved = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );
    _pulseScale = Tween<double>(begin: 0.985, end: 1.015).animate(curved);
    _pulseOpacity = Tween<double>(begin: 0.88, end: 1.0).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldRun = mashwarShouldAnimateContinuous() && !disableAnimations;
    if (shouldRun && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!shouldRun && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final animate = mashwarShouldAnimateContinuous() && !disableAnimations;

    final emblem = Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: const BrandLogo(fontSize: 40, isLight: true),
    );

    return Scaffold(
      key: const ValueKey('mashwar_boot_splash_view'),
      backgroundColor: MashwarBootSplashView.bootBackground,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF061320),
              Color(0xFF092434),
              Color(0xFF061320),
            ],
            stops: [0.0, 0.52, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (animate)
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _pulseOpacity.value,
                        child: Transform.scale(
                          scale: _pulseScale.value,
                          child: child,
                        ),
                      );
                    },
                    child: emblem,
                  )
                else
                  emblem,
                const SizedBox(height: 24),
                const MashwarShimmerBox(
                  width: 132,
                  height: 4,
                  borderRadius: 99,
                  baseColor: MashwarShimmerBox.darkBaseColor,
                  highlightColor: Color(0xFF284868),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
