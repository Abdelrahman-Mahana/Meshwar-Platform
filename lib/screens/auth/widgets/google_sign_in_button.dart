import 'package:flutter/material.dart';

import '../../../core/constants/app_typography.dart';

/// Official 4-color Google "G" emblem rendered via a zero-dependency
/// [CustomPainter] so it stays 100% vector-sharp across Web, Android, and iOS.
class GoogleGEmblem extends StatelessWidget {
  final double size;

  const GoogleGEmblem({
    super.key,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: const _GoogleLogoPainter(),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  static const Color _googleBlue = Color(0xFF4285F4);
  static const Color _googleGreen = Color(0xFF34A853);
  static const Color _googleYellow = Color(0xFFFBBC05);
  static const Color _googleRed = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    // Blue right bar + lower-right arc
    final bluePath = Path()
      ..moveTo(22.56, 12.25)
      ..cubicTo(22.56, 11.47, 22.49, 10.72, 22.36, 10.0)
      ..lineTo(12.0, 10.0)
      ..lineTo(12.0, 14.26)
      ..lineTo(17.92, 14.26)
      ..cubicTo(17.66, 15.63, 16.88, 16.79, 15.71, 17.57)
      ..lineTo(15.71, 20.34)
      ..lineTo(19.28, 20.34)
      ..cubicTo(21.36, 18.42, 22.56, 15.60, 22.56, 12.25)
      ..close();
    canvas.drawPath(
      bluePath,
      Paint()
        ..color = _googleBlue
        ..isAntiAlias = true,
    );

    // Green bottom arc
    final greenPath = Path()
      ..moveTo(12.0, 23.0)
      ..cubicTo(14.97, 23.0, 17.46, 22.02, 19.28, 20.34)
      ..lineTo(15.71, 17.57)
      ..cubicTo(14.73, 18.23, 13.48, 18.63, 12.0, 18.63)
      ..cubicTo(9.14, 18.63, 6.71, 16.70, 5.84, 14.10)
      ..lineTo(2.18, 14.10)
      ..lineTo(2.18, 16.94)
      ..cubicTo(3.99, 20.53, 7.70, 23.0, 12.0, 23.0)
      ..close();
    canvas.drawPath(
      greenPath,
      Paint()
        ..color = _googleGreen
        ..isAntiAlias = true,
    );

    // Yellow left arc
    final yellowPath = Path()
      ..moveTo(5.84, 14.09)
      ..cubicTo(5.62, 13.43, 5.49, 12.73, 5.49, 12.0)
      ..cubicTo(5.49, 11.27, 5.62, 10.57, 5.84, 9.91)
      ..lineTo(5.84, 7.07)
      ..lineTo(2.18, 7.07)
      ..cubicTo(1.43, 8.55, 1.0, 10.22, 1.0, 12.0)
      ..cubicTo(1.0, 13.78, 1.43, 15.45, 2.18, 16.93)
      ..lineTo(5.03, 14.71)
      ..lineTo(5.84, 14.09)
      ..close();
    canvas.drawPath(
      yellowPath,
      Paint()
        ..color = _googleYellow
        ..isAntiAlias = true,
    );

    // Red top arc
    final redPath = Path()
      ..moveTo(12.0, 5.38)
      ..cubicTo(13.62, 5.38, 15.06, 5.94, 16.21, 7.02)
      ..lineTo(19.36, 3.87)
      ..cubicTo(17.45, 2.09, 14.97, 1.0, 12.0, 1.0)
      ..cubicTo(7.70, 1.0, 3.99, 3.47, 2.18, 7.07)
      ..lineTo(5.84, 9.91)
      ..cubicTo(6.71, 7.31, 9.14, 5.38, 12.0, 5.38)
      ..close();
    canvas.drawPath(
      redPath,
      Paint()
        ..color = _googleRed
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GoogleLogoPainter oldDelegate) => false;
}

/// Official Google-branded full-width pill button matching MASHWAR's Welcome
/// auth card geometry in both light and dark modes.
class GoogleSignInButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final bool isDark;
  final bool isCompact;
  final VoidCallback? onTap;

  const GoogleSignInButton({
    super.key,
    required this.label,
    this.isLoading = false,
    this.isDark = false,
    this.isCompact = false,
    required this.onTap,
  });

  static const Color _deepNavy = Color(0xFF0D2440);
  static const Color _lightBorder = Color(0xFFDCE4EE);
  static const Color _darkSurface = Color(0xFF19304D);

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? _darkSurface : Colors.white;
    final fg = isDark ? Colors.white : _deepNavy;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.16) : _lightBorder;
    final height = isCompact ? 48.0 : 54.0;
    final effectiveOnTap = isLoading ? null : onTap;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      elevation: 0,
      child: InkWell(
        onTap: effectiveOnTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.1),
            boxShadow: isDark
                ? const []
                : [
                    BoxShadow(
                      color: _deepNavy.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: fg,
                  ),
                )
              else
                GoogleGEmblem(size: isCompact ? 19 : 21),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.button(color: fg).copyWith(
                    fontSize: isCompact ? 13.5 : 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
