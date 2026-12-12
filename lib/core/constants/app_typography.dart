import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Enterprise typography scale for MASHWAR (Cairo font family).
/// Tuned for calm visual rhythm, scannability, and native Arabic/Latin legibility.

/// How much room a role has on screen.
///
/// A card on a small phone is not the same size as the same card on a tablet.
/// The role carries the numbers for each tier, so a call site asks for the
/// role and the density instead of inventing a font size inline.
enum TypeDensity { ultraCompact, compact, regular, wide }

class AppTypography {
  AppTypography._();

  static const List<String> arabicFontFallback = <String>[
    'Cairo',
    'Noto Sans Arabic',
    'Segoe UI',
    'Tahoma',
    'Arial',
    'sans-serif',
  ];

  // Cairo is loaded per weight by google_fonts, and a weight added afterwards
  // with copyWith does not swap the loaded file: the text renders at the weight
  // the role loaded, whatever copyWith asked for. A role that wants a heavier
  // weight has to load it here. Do not add a role that leans on copyWith to
  // change weight.
  static TextStyle _cairo({
    required double fontSize,
    required FontWeight fontWeight,
    Color color = AppColors.textPrimary,
    double? height,
  }) {
    return GoogleFonts.cairo(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    ).copyWith(
      fontFamilyFallback: arabicFontFallback,
    );
  }

  static double _sizeForDensity(
    TypeDensity density, {
    required double ultraCompact,
    required double compact,
    required double regular,
    required double wide,
  }) {
    switch (density) {
      case TypeDensity.ultraCompact:
        return ultraCompact;
      case TypeDensity.compact:
        return compact;
      case TypeDensity.regular:
        return regular;
      case TypeDensity.wide:
        return wide;
    }
  }

  /// Display / Hero heading — 25px / w800
  static TextStyle largeTitle({Color color = AppColors.navy}) => _cairo(
        fontSize: 25,
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.25,
      );

  /// Section / Screen title — 18px / w700
  static TextStyle title({Color color = AppColors.navy}) => _cairo(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.32,
      );

  /// Primary body copy — 15px / w500
  static TextStyle body({Color color = AppColors.textPrimary}) => _cairo(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: color,
        height: 1.48,
      );

  /// Secondary / supporting body copy — 13.5px / w500
  static TextStyle bodySecondary({Color color = AppColors.textSecondary}) =>
      _cairo(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: color,
        height: 1.45,
      );

  /// Caption / compact metadata — 12px / w500
  static TextStyle bodySmall({Color color = AppColors.textSecondary}) => _cairo(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: color,
        height: 1.4,
      );

  /// Structured field / badge / metadata label — 12px / w600
  static TextStyle label({Color color = AppColors.textSecondary}) => _cairo(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: color,
        height: 1.32,
      );

  /// Card headline — 15.5px / w800.
  ///
  /// Loads w800 directly, unlike the old call sites, which loaded the w700 file
  /// and asked for w800 through copyWith and so rendered at w700. Cards are
  /// heavier on screen now; that is the weight the design asked for. The one line that names a card: the
  /// route, the item, or the person it is about.
  static TextStyle cardTitle({
    Color color = AppColors.navy,
    TypeDensity density = TypeDensity.regular,
  }) =>
      _cairo(
        fontSize: _sizeForDensity(
          density,
          ultraCompact: 14.5,
          compact: 15.5,
          regular: 15.5,
          wide: 15.5,
        ),
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.3,
      );

  /// Card supporting line — 13px / w500. Sits directly under a card headline
  /// and is allowed two lines.
  static TextStyle cardBody({Color color = AppColors.textSecondary}) => _cairo(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: color,
        height: 1.45,
      );

  /// Card footer line — 13.5px / w700 for who and what the card is about.
  static TextStyle cardMeta({Color color = AppColors.navy}) => _cairo(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.3,
      );

  /// Money on a card — 14.5px / w800, the figure a person compares first.
  static TextStyle cardMoney({Color color = AppColors.navy}) => _cairo(
        fontSize: 14.5,
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.25,
      );

  /// Price on a listing card — 17px / w800. Only where the money is what the
  /// person is comparing across cards; a footer money detail stays cardMoney.
  static TextStyle cardPrice({Color color = AppColors.navy}) => _cairo(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.2,
      );

  /// Service tile title — 13px / w800, 11.5 on a small phone, 14 on a wide
  /// layout. A tile is not a card headline: it has to survive three columns
  /// on a 320-wide screen without clipping.
  static TextStyle tileTitle({
    Color color = AppColors.navy,
    TypeDensity density = TypeDensity.compact,
  }) =>
      _cairo(
        fontSize: _sizeForDensity(
          density,
          ultraCompact: 11.5,
          compact: 13,
          regular: 13,
          wide: 14,
        ),
        // Cairo is loaded per weight by google_fonts, and a weight applied
        // afterwards through copyWith does not swap the loaded file. The tile
        // has always rendered from the w500 file, so keep loading that one and
        // ask for w800 on top, exactly as the call sites used to.
        fontWeight: FontWeight.w500,
        color: color,
        height: 1.2,
      ).copyWith(fontWeight: FontWeight.w800);

  /// Service tile caption — 11px / w500, 10 on a small phone.
  static TextStyle tileCaption({
    Color color = AppColors.textSecondary,
    TypeDensity density = TypeDensity.compact,
  }) =>
      _cairo(
        fontSize: _sizeForDensity(
          density,
          ultraCompact: 10,
          compact: 11,
          regular: 11,
          wide: 11,
        ),
        // Same reason as tileTitle: the caption has always come from the w600
        // file with the weight adjusted on top.
        fontWeight: FontWeight.w600,
        color: color,
        height: 1.2,
      ).copyWith(fontWeight: FontWeight.w500);

  /// Hero headline on the home banner — 28px / w900, 23 on a small phone and
  /// 34 on a wide layout.
  static TextStyle heroTitle({
    Color color = AppColors.navy,
    TypeDensity density = TypeDensity.regular,
  }) =>
      _cairo(
        fontSize: _sizeForDensity(
          density,
          ultraCompact: 23,
          compact: 28,
          regular: 28,
          wide: 34,
        ),
        fontWeight: FontWeight.w900,
        color: color,
        height: 1.18,
      );

  /// The line under a hero headline — 15px / w500, 13 on a small phone.
  static TextStyle heroSubtitle({
    Color color = AppColors.textSecondary,
    TypeDensity density = TypeDensity.regular,
  }) =>
      _cairo(
        fontSize: _sizeForDensity(
          density,
          ultraCompact: 13,
          compact: 15,
          regular: 15,
          wide: 15,
        ),
        fontWeight: FontWeight.w500,
        color: color,
        height: 1.45,
      );

  /// The label inside a segmented control — 14px, 12.5 on a small phone. The
  /// selected side is heavier, and the role loads that weight rather than
  /// asking for it after the fact.
  static TextStyle segmentLabel({
    required bool selected,
    Color color = AppColors.navy,
    TypeDensity density = TypeDensity.regular,
  }) =>
      _cairo(
        fontSize: _sizeForDensity(
          density,
          ultraCompact: 12.5,
          compact: 14,
          regular: 14,
          wide: 14,
        ),
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        color: color,
        height: 1.3,
      );

  /// Section heading on a screen — 17.5px / w800.
  static TextStyle sectionTitle({Color color = AppColors.navy}) => _cairo(
        fontSize: 17.5,
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.3,
      );

  /// The title of a row in a settings or account list — 14px / w600, 13 on a
  /// small phone.
  static TextStyle rowTitle({
    Color color = AppColors.navy,
    TypeDensity density = TypeDensity.regular,
  }) =>
      _cairo(
        fontSize: _sizeForDensity(
          density,
          ultraCompact: 13,
          compact: 14,
          regular: 14,
          wide: 14,
        ),
        fontWeight: FontWeight.w600,
        color: color,
        height: 1.35,
      );

  /// Primary CTA button text — 15px / w700
  static TextStyle button({Color color = Colors.white}) => _cairo(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.2,
      );

  /// Brand wordmark — Cairo w800
  static TextStyle brandLogo({
    double size = 32,
    Color color = AppColors.navy,
  }) =>
      _cairo(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.1,
      );
}
