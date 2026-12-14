import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../state/admin_provider.dart';

/// Semantic theme tokens supporting both Crisp Saudi Executive Light & NOC Dark modes.
class AdminThemeTokens {
  final bool isDark;

  const AdminThemeTokens(this.isDark);

  factory AdminThemeTokens.of(BuildContext context) {
    final admin = context.watch<AdminProvider?>();
    return AdminThemeTokens(admin?.isDarkMode ?? false);
  }

  static const Color deepNavy = Color(0xFF0A2240);
  static const Color deepNavyDark = Color(0xFF061529);
  static const Color warmGold = Color(0xFFF5A524);
  static const Color saudiEmerald = Color(0xFF006C35);
  static const Color saudiEmeraldBright = Color(0xFF10B981);
  static const Color saudiEmeraldDark = Color(0xFF004D26);

  Color get scaffoldBg => isDark ? const Color(0xFF0A1422) : const Color(0xFFF4F7FB);
  Color get surface => isDark ? const Color(0xFF102033) : Colors.white;
  Color get surfaceAlt => isDark ? const Color(0xFF152940) : const Color(0xFFF8FAFC);
  Color get surfaceMuted => isDark ? const Color(0xFF1C3552) : const Color(0xFFEEF2F7);
  Color get border => isDark ? const Color(0xFF233F5E) : const Color(0xFFE2E8F0);
  Color get textPrimary => isDark ? const Color(0xFFF8FAFC) : deepNavy;
  Color get textSecondary => isDark ? const Color(0xFF94A3B8) : const Color(0xFF5B6470);
  Color get headerBg => isDark ? const Color(0xFF0D1B2C) : Colors.white;

  Color get accentPrimary => isDark ? warmGold : deepNavy;
  Color get accentGold => warmGold;
  Color get accentSaudiEmerald => isDark ? saudiEmeraldBright : saudiEmerald;
  Color get accentMaroon => saudiEmerald;
  Color get accentTeal => isDark ? const Color(0xFF2DD4BF) : AppColors.teal;
  Color get accentCoral => isDark ? const Color(0xFFF87171) : AppColors.coral;
  Color get tableHeaderBg => isDark ? const Color(0xFF14273D) : const Color(0xFFF4F7FB);
  Color get selectedRowBg => isDark ? const Color(0xFF1B3048) : const Color(0xFFF1F5F9);
}

/// Responsive layout wrapper & padding scaler across 320px Mobile -> 1920px+ Wide Desktop.
class AdminPageBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const AdminPageBody({
    super.key,
    required this.child,
    this.maxWidth = 1680,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final double pad = w < 420
            ? 12
            : (w < 900 ? 16 : 24);
        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Enterprise KPI card with icon badge, tabular figure, delta pill, and sparkline.
class AdminKpiCard extends StatelessWidget {
  static const List<double> _defaultSparkPoints = [
    0.3,
    0.45,
    0.4,
    0.62,
    0.58,
    0.78,
    0.92,
  ];

  final String title;
  final String value;
  final String deltaText;
  final Color accentColor;
  final IconData icon;
  final List<double>? sparkPoints;
  final VoidCallback? onTap;

  const AdminKpiCard({
    super.key,
    required this.title,
    required this.value,
    required this.deltaText,
    required this.accentColor,
    required this.icon,
    this.sparkPoints,
    this.onTap,
  });

  static bool _isZeroMetricValue(String raw) {
    final match = RegExp(r'-?\d+(?:[.,]\d+)?').firstMatch(raw);
    if (match == null) return false;
    final parsed = double.tryParse(match.group(0)!.replaceAll(',', ''));
    return parsed != null && parsed == 0;
  }

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    final isZeroValue = sparkPoints == null && _isZeroMetricValue(value);
    final effectiveSparkPoints =
        isZeroValue ? const <double>[] : (sparkPoints ?? _defaultSparkPoints);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: accentColor.withValues(alpha: t.isDark ? 0.10 : 0.05),
        splashColor: accentColor.withValues(alpha: t.isDark ? 0.16 : 0.08),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: t.isDark
                  ? t.border
                  : const Color(0xFFDCE4EE),
              width: 1,
            ),
            boxShadow: t.isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: AdminThemeTokens.deepNavy.withValues(alpha: 0.045),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                    BoxShadow(
                      color: AdminThemeTokens.deepNavy.withValues(alpha: 0.02),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: t.isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: accentColor.withValues(alpha: t.isDark ? 0.32 : 0.18),
                        width: 0.8,
                      ),
                    ),
                    child: Icon(icon, size: 18, color: accentColor),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: t.textPrimary,
                          letterSpacing: -0.6,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  if (effectiveSparkPoints.length >= 2) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 54,
                      height: 24,
                      child: CustomPaint(
                        painter: _SparklinePainter(
                          points: effectiveSparkPoints,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: t.isDark ? 0.18 : 0.09),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: accentColor.withValues(alpha: t.isDark ? 0.28 : 0.16),
                          width: 0.7,
                        ),
                      ),
                      child: Text(
                        deltaText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: t.textSecondary.withValues(alpha: 0.75),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> points;
  final Color color;

  const _SparklinePainter({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path();
    final stepX = size.width / (points.length - 1);
    for (int i = 0; i < points.length; i++) {
      final x = i * stepX;
      final y = size.height - (points[i].clamp(0.05, 1.0) * (size.height - 4)) - 2;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.points != points;
}

/// High-contrast SaaS filter pill replacing bare ChoiceChip / FilterChip.
/// Guaranteed 4.5:1+ contrast across Light & Dark NOC modes in every state.
class AdminFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final IconData? icon;
  final Color? accentColor;

  const AdminFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.icon,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    final Color effectiveAccent = accentColor ?? AdminThemeTokens.warmGold;

    final Color bgColor;
    final Color fgColor;
    final Color borderColor;
    final Color hoverColor;

    if (t.isDark) {
      if (selected) {
        bgColor = AdminThemeTokens.warmGold;
        fgColor = AdminThemeTokens.deepNavy;
        borderColor = AdminThemeTokens.warmGold;
        hoverColor = AdminThemeTokens.deepNavy.withValues(alpha: 0.08);
      } else {
        bgColor = const Color(0xFF162B42);
        fgColor = const Color(0xFFF8FAFC);
        borderColor = const Color(0xFF2C4A6E);
        hoverColor = AdminThemeTokens.warmGold.withValues(alpha: 0.12);
      }
    } else {
      if (selected) {
        bgColor = AdminThemeTokens.deepNavy;
        fgColor = Colors.white;
        borderColor = AdminThemeTokens.deepNavy;
        hoverColor = Colors.white.withValues(alpha: 0.10);
      } else {
        bgColor = Colors.white;
        fgColor = AdminThemeTokens.deepNavy;
        borderColor = const Color(0xFFCBD5E1);
        hoverColor = AdminThemeTokens.deepNavy.withValues(alpha: 0.05);
      }
    }

    final Color dotColor = t.isDark
        ? (selected ? AdminThemeTokens.deepNavy : effectiveAccent)
        : (selected ? AdminThemeTokens.warmGold : effectiveAccent);

    final Color countBg = t.isDark
        ? (selected
            ? AdminThemeTokens.deepNavy.withValues(alpha: 0.16)
            : const Color(0xFF233F5E))
        : (selected
            ? AdminThemeTokens.warmGold
            : const Color(0xFFE2E8F0));

    final Color countFg = t.isDark
        ? (selected ? AdminThemeTokens.deepNavy : const Color(0xFFF8FAFC))
        : AdminThemeTokens.deepNavy;

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor, width: selected ? 1.2 : 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: hoverColor,
        splashColor: hoverColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected
                      ? (t.isDark ? AdminThemeTokens.deepNavy : AdminThemeTokens.warmGold)
                      : fgColor,
                ),
                const SizedBox(width: 5),
              ] else if (selected && count == null) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: countBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: countFg,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Adaptive Section Card container used consistently across all admin screens.
class AdminSectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AdminSectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: t.isDark ? t.border : const Color(0xFFDCE4EE),
          width: 1,
        ),
        boxShadow: t.isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.20),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: AdminThemeTokens.deepNavy.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: AdminThemeTokens.deepNavy.withValues(alpha: 0.015),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// Automatically switches between crisp touch-friendly Mobile Cards (<760px)
/// and horizontally scrollable Enterprise DataTables (>=760px).
class AdminAdaptiveDataView<T> extends StatelessWidget {
  final List<T> items;
  final List<DataColumn> columns;
  final DataRow Function(T item) buildRow;
  final Widget Function(BuildContext context, T item) buildMobileCard;
  final Widget? emptyState;
  final double minTableWidth;

  const AdminAdaptiveDataView({
    super.key,
    required this.items,
    required this.columns,
    required this.buildRow,
    required this.buildMobileCard,
    this.emptyState,
    this.minTableWidth = 820,
  });

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    if (items.isEmpty) {
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      return emptyState ??
          Padding(
            padding: const EdgeInsets.all(36),
            child: Center(
              child: Text(
                isAr ? 'لا توجد بيانات مطابقة للعرض' : 'No matching records found',
                style: TextStyle(color: t.textSecondary, fontWeight: FontWeight.w600),
              ),
            ),
          );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < items.length; i++) ...[
                buildMobileCard(context, items[i]),
                if (i < items.length - 1) const SizedBox(height: 10),
              ],
            ],
          );
        }

        final targetW = math.max(constraints.maxWidth, minTableWidth);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: targetW),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(t.tableHeaderBg),
              headingTextStyle: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: t.textPrimary,
              ),
              dataTextStyle: TextStyle(
                fontSize: 13,
                color: t.textPrimary,
              ),
              dataRowMinHeight: 62,
              dataRowMaxHeight: 70,
              columnSpacing: 20,
              horizontalMargin: 16,
              dividerThickness: 0.7,
              columns: columns,
              rows: items.map(buildRow).toList(),
            ),
          ),
        );
      },
    );
  }
}

/// Pure Flutter CustomPainter Area & Line Telemetry Chart for Dashboard & DevOps SRE.
class AdminTelemetryLineChart extends StatelessWidget {
  final List<double> primarySeries;
  final List<double>? secondarySeries;
  final List<String> labels;
  final Color primaryColor;
  final Color secondaryColor;
  final double height;

  const AdminTelemetryLineChart({
    super.key,
    required this.primarySeries,
    this.secondarySeries,
    required this.labels,
    this.primaryColor = AppColors.teal,
    this.secondaryColor = AppColors.gold,
    this.height = 170,
  });

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _TelemetryChartPainter(
              primarySeries: primarySeries,
              secondarySeries: secondarySeries,
              primaryColor: primaryColor,
              secondaryColor: secondaryColor,
              gridColor: t.border,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: labels
              .map(
                (lbl) => Flexible(
                  child: Text(
                    lbl,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _TelemetryChartPainter extends CustomPainter {
  final List<double> primarySeries;
  final List<double>? secondarySeries;
  final Color primaryColor;
  final Color secondaryColor;
  final Color gridColor;

  const _TelemetryChartPainter({
    required this.primarySeries,
    this.secondarySeries,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;

    for (int g = 0; g < 4; g++) {
      final y = (size.height - 12) * (g / 3) + 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    double maxVal = 1.0;
    for (final v in primarySeries) {
      if (v > maxVal) maxVal = v;
    }
    if (secondarySeries != null) {
      for (final v in secondarySeries!) {
        if (v > maxVal) maxVal = v;
      }
    }

    _drawSeries(canvas, size, primarySeries, maxVal, primaryColor, fill: true);
    if (secondarySeries != null && secondarySeries!.length >= 2) {
      _drawSeries(canvas, size, secondarySeries!, maxVal, secondaryColor, fill: false);
    }
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<double> values,
    double maxVal,
    Color color, {
    required bool fill,
  }) {
    if (values.length < 2) return;
    final linePath = Path();
    final fillPath = Path();
    final stepX = size.width / (values.length - 1);

    for (int i = 0; i < values.length; i++) {
      final x = i * stepX;
      final norm = (values[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - 10 - (norm * (size.height - 20));
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height - 6);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3.2, Paint()..color = color);
    }
    fillPath.lineTo((values.length - 1) * stepX, size.height - 6);
    fillPath.close();

    if (fill) {
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.24),
              color.withValues(alpha: 0.01),
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
    }
    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TelemetryChartPainter oldDelegate) {
    return !listEquals(primarySeries, oldDelegate.primarySeries) ||
        !listEquals(secondarySeries, oldDelegate.secondarySeries) ||
        primaryColor != oldDelegate.primaryColor ||
        secondaryColor != oldDelegate.secondaryColor ||
        gridColor != oldDelegate.gridColor;
  }
}

/// Spotlight Command Palette Dialog (`Ctrl+K` / `/`) for instant navigation across any section or record.
class AdminCommandPaletteDialog extends StatefulWidget {
  final ValueChanged<int> onNavigate;

  const AdminCommandPaletteDialog({super.key, required this.onNavigate});

  @override
  State<AdminCommandPaletteDialog> createState() => _AdminCommandPaletteDialogState();
}

class _AdminCommandPaletteDialogState extends State<AdminCommandPaletteDialog> {
  final TextEditingController _queryController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    final admin = context.watch<AdminProvider>();
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final results = admin.searchGlobal(_query, isAr);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 540),
        child: Container(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: t.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: TextField(
                  controller: _queryController,
                  autofocus: true,
                  style: TextStyle(color: t.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: isAr
                        ? 'ابحث عن شاشة، تسوية #SA، خدمة، محور، أو Flag...'
                        : 'Jump to module, #SA settlement, user, corridor, or flag...',
                    hintStyle: TextStyle(color: t.textSecondary, fontSize: 13),
                    prefixIcon: Icon(Icons.search_rounded, color: t.accentPrimary),
                    suffixIcon: IconButton(
                      icon: Icon(Icons.close_rounded, color: t.textSecondary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.border),
                    ),
                  ),
                ),
              ),
              Divider(height: 1, color: t.border),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Text(
                          isAr ? 'لا توجد نتائج مطابقة' : 'No matching records found',
                          style: TextStyle(color: t.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(8),
                        itemCount: results.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: t.border.withValues(alpha: 0.5)),
                        itemBuilder: (ctx, i) {
                          final r = results[i];
                          return ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            leading: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: t.accentTeal.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                r.categoryTag,
                                style: TextStyle(
                                  color: t.accentTeal,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              r.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              r.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: t.textSecondary, fontSize: 11),
                            ),
                            trailing: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: t.textSecondary),
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onNavigate(r.targetMenuIndex);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a zoomable full-size lightbox modal for inspecting KYC documents,
/// transfer proofs, or settlement receipts.
Future<void> showAdminImageLightbox(
  BuildContext context, {
  required String imageUrl,
  required String title,
  String? subtitle,
  required bool isAr,
}) async {
  final cleanUrl = imageUrl.trim();
  if (cleanUrl.isEmpty) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      final t = AdminThemeTokens.of(ctx);
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880, maxHeight: 720),
          child: Container(
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            if (subtitle != null && subtitle.trim().isNotEmpty)
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: isAr ? 'نسخ الرابط' : 'Copy URL',
                            icon: Icon(Icons.copy_rounded, size: 18, color: t.textPrimary),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: cleanUrl));
                              ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr ? 'تم نسخ رابط المستند' : 'Document URL copied',
                                  ),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            },
                          ),
                          IconButton(
                            tooltip: isAr ? 'فتح في علامة تبويب جديدة' : 'Open in new tab',
                            icon: Icon(Icons.open_in_new_rounded, size: 18, color: t.accentTeal),
                            onPressed: () async {
                              final uri = Uri.tryParse(cleanUrl);
                              if (uri != null) {
                                try {
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                } catch (_) {}
                              }
                            },
                          ),
                          IconButton(
                            tooltip: isAr ? 'إغلاق' : 'Close',
                            icon: Icon(Icons.close_rounded, size: 20, color: t.textPrimary),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: t.border),
                Expanded(
                  child: Container(
                    color: Colors.black.withValues(alpha: t.isDark ? 0.45 : 0.06),
                    child: InteractiveViewer(
                      minScale: 0.6,
                      maxScale: 5.0,
                      child: Center(
                        child: Image.network(
                          cleanUrl,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return const Center(
                              child: CircularProgressIndicator(strokeWidth: 2.4),
                            );
                          },
                          errorBuilder: (context, _, __) {
                            return Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.broken_image_outlined,
                                    size: 44,
                                    color: t.textSecondary,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    isAr
                                        ? 'تعذّر عرض معاينة الصورة مباشرة'
                                        : 'Unable to render image inline',
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  SelectableText(
                                    cleanUrl,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: t.textSecondary,
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    isAr
                        ? 'اسحب أو كبّر الصورة لفحص تفاصيل الهوية والوثائق بوضوح'
                        : 'Pinch or scroll to zoom and inspect document details',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.textSecondary, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Real `Image.network` thumbnail card with tap-to-zoom lightbox and an explicit
/// muted "Not uploaded / لم يتم الرفع" placeholder when the URL is absent.
class AdminDocumentThumbnailCard extends StatelessWidget {
  final String label;
  final String? imageUrl;
  final IconData fallbackIcon;
  final bool isAr;
  final double width;
  final double height;
  final bool showCopyButton;
  final String? subtitle;

  const AdminDocumentThumbnailCard({
    super.key,
    required this.label,
    required this.imageUrl,
    required this.isAr,
    this.fallbackIcon = Icons.badge_outlined,
    this.width = 148,
    this.height = 122,
    this.showCopyButton = false,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    final cleanUrl = (imageUrl ?? '').trim();
    final hasImage = cleanUrl.isNotEmpty;

    if (!hasImage) {
      return Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: t.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: t.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.hide_image_outlined,
              color: t.textSecondary.withValues(alpha: 0.65),
              size: 22,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: t.surfaceMuted,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isAr ? 'لم يتم الرفع' : 'Not uploaded',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => showAdminImageLightbox(
          context,
          imageUrl: cleanUrl,
          title: label,
          subtitle: subtitle,
          isAr: isAr,
        ),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: t.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: t.accentTeal.withValues(alpha: 0.55)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      cleanUrl,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.accentTeal,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, _, __) {
                        return Container(
                          color: t.surfaceMuted,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(fallbackIcon, size: 20, color: t.accentTeal),
                              const SizedBox(height: 2),
                              Text(
                                isAr ? 'اضغط للمعاينة' : 'Tap to view',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: t.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    PositionedDirectional(
                      top: 5,
                      end: 5,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.58),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.zoom_in_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    ),
                    if (showCopyButton)
                      PositionedDirectional(
                        top: 5,
                        start: 5,
                        child: InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: cleanUrl));
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAr ? 'تم نسخ رابط المستند' : 'Copied document URL',
                                ),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.58),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.copy_rounded,
                              color: Colors.white,
                              size: 13,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                color: t.surface,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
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

/// Reusable contextual multi-row selection toolbar replacing normal filter pills
/// whenever one or more table/card rows are selected.
class AdminSelectionToolbar extends StatelessWidget {
  final int selectedCount;
  final bool isArabic;
  final VoidCallback onClearSelection;
  final List<Widget> actions;

  const AdminSelectionToolbar({
    super.key,
    required this.selectedCount,
    required this.isArabic,
    required this.onClearSelection,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    final Color surfaceColor =
        t.isDark ? const Color(0xFF1A2F47) : const Color(0xFFEEF2F6);
    final Color borderColor =
        t.isDark ? const Color(0xFF2D4C6E) : const Color(0xFFCBD5E1);
    final Color pillBg =
        t.isDark ? AdminThemeTokens.warmGold : AdminThemeTokens.deepNavy;
    final Color pillFg =
        t.isDark ? AdminThemeTokens.deepNavy : Colors.white;

    return Container(
      key: const ValueKey('admin_selection_toolbar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 14,
                      color: pillFg,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isArabic
                          ? 'تم تحديد $selectedCount عنصر'
                          : '$selectedCount selected',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: pillFg,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: t.textSecondary,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: borderColor.withValues(alpha: 0.7)),
                  ),
                ),
                onPressed: onClearSelection,
                icon: const Icon(Icons.close_rounded, size: 15),
                label: Text(
                  isArabic ? 'إلغاء التحديد' : 'Clear Selection',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            ),
        ],
      ),
    );
  }
}
