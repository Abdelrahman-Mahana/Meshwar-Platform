import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';
import '../constants/app_dimens.dart';
import '../constants/app_typography.dart';

/// Executive Gulf-style semantic palette tokens for MASHWAR (Saudi Arabia).
class GulfPalette {
  GulfPalette._();

  static const Color navy = Color(0xFF092B43);
  static const Color teal = Color(0xFF0F766E);
  static const Color amber = Color(0xFFF5A524);
  static const Color pearl = Color(0xFFF5F8F8);
  static const Color slate = Color(0xFF64748B);
  static const Color success = Color(0xFF15803D);
  static const Color safetyRed = Color(0xFFDC2626);

  // Subtle tinted Gulf surfaces and borders
  static const Color navySurface = Color(0xFFE8EFF5);
  static const Color tealSurface = Color(0xFFE6F4F1);
  static const Color amberSurface = Color(0xFFFEF6E7);
  static const Color successSurface = Color(0xFFECFDF3);
  static const Color safetyRedSurface = Color(0xFFFEF2F2);
  static const Color border = Color(0xFFDCE5EA);

  // Clean Gulf card & surface radii (14–16px)
  static const double cardRadius = 16.0;
  static const double surfaceRadius = 14.0;
}

class AppTheme {
  AppTheme._();

  // Official Gulf-Style Palette Tokens exposed on AppTheme
  static const Color gulfNavy = GulfPalette.navy;
  static const Color gulfTeal = GulfPalette.teal;
  static const Color gulfAmber = GulfPalette.amber;
  static const Color gulfPearl = GulfPalette.pearl;
  static const Color gulfSlate = GulfPalette.slate;
  static const Color gulfSuccess = GulfPalette.success;
  static const Color gulfSafetyRed = GulfPalette.safetyRed;

  // Companion Gulf Surface & Geometry Tokens
  static const Color gulfNavySurface = GulfPalette.navySurface;
  static const Color gulfTealSurface = GulfPalette.tealSurface;
  static const Color gulfAmberSurface = GulfPalette.amberSurface;
  static const Color gulfSuccessSurface = GulfPalette.successSurface;
  static const Color gulfSafetyRedSurface = GulfPalette.safetyRedSurface;
  static const Color gulfBorder = GulfPalette.border;
  static const double gulfCardRadius = GulfPalette.cardRadius;
  static const double gulfSurfaceRadius = GulfPalette.surfaceRadius;

  static ThemeData get lightTheme {
    final baseTextTheme = GoogleFonts.cairoTextTheme().copyWith(
      headlineLarge: AppTypography.largeTitle(color: gulfNavy),
      headlineMedium: AppTypography.largeTitle(color: gulfNavy),
      titleLarge: AppTypography.title(color: gulfNavy),
      titleMedium:
          AppTypography.body(color: gulfNavy).copyWith(fontWeight: FontWeight.w700),
      titleSmall: AppTypography.bodySecondary(color: gulfNavy)
          .copyWith(fontWeight: FontWeight.w600),
      bodyLarge: AppTypography.body(color: gulfNavy),
      bodyMedium: AppTypography.bodySecondary(color: gulfNavy),
      bodySmall: AppTypography.bodySmall(color: gulfSlate),
      labelLarge: AppTypography.button(color: gulfNavy),
      labelMedium: AppTypography.label(color: gulfSlate),
      labelSmall: AppTypography.bodySmall(color: gulfSlate),
    );

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: gulfPearl,
      primaryColor: gulfNavy,
      canvasColor: Colors.white,
      dividerColor: gulfBorder,
      splashColor: gulfNavy.withValues(alpha: 0.05),
      highlightColor: gulfNavy.withValues(alpha: 0.03),
      hoverColor: gulfNavy.withValues(alpha: 0.03),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      colorScheme: const ColorScheme.light(
        primary: gulfNavy,
        onPrimary: Colors.white,
        secondary: gulfAmber,
        onSecondary: gulfNavy,
        tertiary: gulfTeal,
        onTertiary: Colors.white,
        surface: AppColors.cardBg,
        onSurface: gulfNavy,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: gulfPearl,
        surfaceTint: Colors.transparent,
        outline: gulfBorder,
        outlineVariant: gulfBorder,
        error: gulfSafetyRed,
        onError: Colors.white,
      ),
      textTheme: baseTextTheme,
      primaryTextTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: gulfNavy,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: gulfNavy, size: 22),
        actionsIconTheme: const IconThemeData(color: gulfNavy, size: 22),
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          color: gulfNavy,
          height: 1.28,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: gulfBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(gulfCardRadius),
          side: const BorderSide(
            color: gulfBorder,
            width: AppDimens.borderWidth,
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(gulfCardRadius),
          side: const BorderSide(
            color: gulfBorder,
            width: AppDimens.borderWidth,
          ),
        ),
        titleTextStyle: AppTypography.title(color: gulfNavy),
        contentTextStyle: AppTypography.bodySecondary(color: gulfNavy),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shadowColor: gulfNavy.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          side: const BorderSide(
            color: gulfBorder,
            width: AppDimens.borderWidth,
          ),
        ),
        textStyle: AppTypography.bodySecondary(color: gulfNavy),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppDimens.radiusBottomSheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
        ),
        backgroundColor: gulfNavy,
        contentTextStyle: AppTypography.bodySecondary(color: Colors.white),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: gulfNavy,
        disabledColor: gulfPearl,
        surfaceTintColor: Colors.transparent,
        side: const BorderSide(
          color: gulfBorder,
          width: AppDimens.borderWidth,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusChip),
        ),
        labelStyle: AppTypography.label(color: gulfNavy),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) return gulfNavy;
            return Colors.white;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) return Colors.white;
            return gulfNavy;
          }),
          side: const WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: gulfBorder, width: AppDimens.borderWidth),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(gulfSurfaceRadius),
            ),
          ),
          textStyle: WidgetStatePropertyAll<TextStyle>(
            GoogleFonts.cairo(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: AppTypography.bodySecondary(
          color: gulfSlate.withValues(alpha: 0.78),
        ),
        labelStyle: AppTypography.bodySecondary(color: gulfSlate),
        floatingLabelStyle: AppTypography.label(color: gulfNavy),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          borderSide: const BorderSide(
            color: gulfBorder,
            width: AppDimens.borderWidth,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          borderSide: const BorderSide(
            color: gulfBorder,
            width: AppDimens.borderWidth,
          ),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          borderSide: BorderSide(
            color: gulfBorder.withValues(alpha: 0.7),
            width: AppDimens.borderWidth,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          borderSide: const BorderSide(
            color: gulfTeal,
            width: AppDimens.borderWidthFocused,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          borderSide: const BorderSide(
            color: gulfSafetyRed,
            width: AppDimens.borderWidthError,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          borderSide: const BorderSide(
            color: gulfSafetyRed,
            width: AppDimens.borderWidthFocused,
          ),
        ),
        errorStyle: AppTypography.label(color: gulfSafetyRed),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: gulfNavy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: gulfBorder,
          disabledForegroundColor: gulfSlate,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          minimumSize: const Size(0, AppDimens.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          ),
          textStyle: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: gulfNavy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: gulfBorder,
          disabledForegroundColor: gulfSlate,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          minimumSize: const Size(0, AppDimens.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          ),
          textStyle: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: gulfNavy,
          disabledBackgroundColor: gulfPearl,
          disabledForegroundColor: gulfSlate.withValues(alpha: 0.65),
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          minimumSize: const Size(0, AppDimens.secondaryButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          side: const BorderSide(
            color: gulfBorder,
            width: AppDimens.borderWidth,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(gulfSurfaceRadius),
          ),
          textStyle: GoogleFonts.cairo(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: gulfNavy,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusSmall),
          ),
          textStyle: GoogleFonts.cairo(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: gulfNavy,
        unselectedItemColor: gulfSlate,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: GoogleFonts.cairo(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
        unselectedLabelStyle: GoogleFonts.cairo(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          height: 1.25,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.white,
        elevation: 0,
        indicatorColor: gulfTealSurface,
        selectedIconTheme: const IconThemeData(color: gulfNavy, size: 22),
        unselectedIconTheme: const IconThemeData(color: gulfSlate, size: 22),
        selectedLabelTextStyle: GoogleFonts.cairo(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: gulfNavy,
        ),
        unselectedLabelTextStyle: GoogleFonts.cairo(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: gulfSlate,
        ),
      ),
    );
  }

  /// Dark variant of [lightTheme]. Built from the same tokens so the two stay
  /// one system; only the surface, border and text values differ.
  static ThemeData get darkTheme {
    final base = lightTheme;
    final darkTextTheme = GoogleFonts.cairoTextTheme().copyWith(
      headlineLarge: AppTypography.largeTitle(color: MashwarDarkPalette.textPrimary),
      headlineMedium: AppTypography.largeTitle(color: MashwarDarkPalette.textPrimary),
      titleLarge: AppTypography.title(color: MashwarDarkPalette.textPrimary),
      titleMedium: AppTypography.body(color: MashwarDarkPalette.textPrimary)
          .copyWith(fontWeight: FontWeight.w700),
      titleSmall: AppTypography.bodySecondary(color: MashwarDarkPalette.textPrimary)
          .copyWith(fontWeight: FontWeight.w600),
      bodyLarge: AppTypography.body(color: MashwarDarkPalette.textPrimary),
      bodyMedium: AppTypography.bodySecondary(color: MashwarDarkPalette.textPrimary),
      bodySmall: AppTypography.bodySmall(color: MashwarDarkPalette.textSecondary),
      labelLarge: AppTypography.button(color: MashwarDarkPalette.textPrimary),
      labelMedium: AppTypography.label(color: MashwarDarkPalette.textSecondary),
      labelSmall: AppTypography.bodySmall(color: MashwarDarkPalette.textSecondary),
    );

    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: MashwarDarkPalette.page,
      canvasColor: MashwarDarkPalette.surface,
      primaryColor: gulfAmber,
      dividerColor: MashwarDarkPalette.border,
      colorScheme: const ColorScheme.dark(
        primary: gulfAmber,
        onPrimary: GulfPalette.navy,
        secondary: gulfTeal,
        onSecondary: Colors.white,
        tertiary: gulfAmber,
        onTertiary: GulfPalette.navy,
        surface: MashwarDarkPalette.surface,
        onSurface: MashwarDarkPalette.textPrimary,
        surfaceContainerLowest: MashwarDarkPalette.page,
        surfaceContainerLow: MashwarDarkPalette.surfaceAlt,
        surfaceTint: Colors.transparent,
        outline: MashwarDarkPalette.border,
        outlineVariant: MashwarDarkPalette.border,
        error: Color(0xFFF87171),
        onError: GulfPalette.navy,
      ),
      textTheme: darkTextTheme,
      primaryTextTheme: darkTextTheme,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? Colors.white
                : MashwarDarkPalette.textSecondary),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.teal
                : MashwarDarkPalette.surfaceAlt),
        trackOutlineColor: const WidgetStatePropertyAll<Color>(
            MashwarDarkPalette.border),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: MashwarDarkPalette.surface,
        foregroundColor: MashwarDarkPalette.textPrimary,
        iconTheme: const IconThemeData(color: MashwarDarkPalette.textPrimary, size: 22),
        actionsIconTheme:
            const IconThemeData(color: MashwarDarkPalette.textPrimary, size: 22),
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          color: MashwarDarkPalette.textPrimary,
          height: 1.28,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: MashwarDarkPalette.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: base.cardTheme.copyWith(
        color: MashwarDarkPalette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(gulfCardRadius),
          side: const BorderSide(
            color: MashwarDarkPalette.border,
            width: AppDimens.borderWidth,
          ),
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: MashwarDarkPalette.surface,
        titleTextStyle: AppTypography.title(color: MashwarDarkPalette.textPrimary),
        contentTextStyle:
            AppTypography.bodySecondary(color: MashwarDarkPalette.textSecondary),
      ),
      popupMenuTheme: base.popupMenuTheme.copyWith(
        color: MashwarDarkPalette.surface,
        textStyle: AppTypography.bodySecondary(color: MashwarDarkPalette.textPrimary),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: MashwarDarkPalette.surface,
      ),
      bottomNavigationBarTheme: base.bottomNavigationBarTheme.copyWith(
        backgroundColor: MashwarDarkPalette.surface,
        selectedItemColor: gulfAmber,
        unselectedItemColor: MashwarDarkPalette.textMuted,
      ),
      navigationRailTheme: base.navigationRailTheme.copyWith(
        backgroundColor: MashwarDarkPalette.surface,
        indicatorColor: MashwarDarkPalette.surfaceAlt,
        selectedIconTheme: const IconThemeData(color: gulfAmber, size: 22),
        unselectedIconTheme:
            const IconThemeData(color: MashwarDarkPalette.textMuted, size: 22),
      ),
    );
  }
}

/// Dark variant of the same Gulf system. Every value is derived from the navy,
/// teal and amber already in [AppColors] / [GulfPalette]; no light value moves
/// and no new brand colour is introduced.
class MashwarDarkPalette {
  MashwarDarkPalette._();

  static const Color page = Color(0xFF08192A);
  static const Color surface = Color(0xFF102A42);
  static const Color surfaceAlt = Color(0xFF17354F);
  /// Raised from #25445F so a hairline still reads on surfaceAlt.
  static const Color border = Color(0xFF2E5474);
  static const Color textPrimary = Color(0xFFF2F6FA);
  /// Raised from #AFC2D4: the old value only just cleared 4.5:1 on the card
  /// surface and read as disabled text on the route line of a trip card.
  static const Color textSecondary = Color(0xFFC4D6E6);
  static const Color textMuted = Color(0xFF8AA1B6);
}

/// Theme-aware surface tokens for customer screens. Light resolves to the
/// existing palette values unchanged; dark resolves to [MashwarDarkPalette].
extension MashwarThemeX on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
  Color get mwPage => isDarkMode ? MashwarDarkPalette.page : AppColors.sand;
  Color get mwCard => isDarkMode ? MashwarDarkPalette.surface : Colors.white;
  Color get mwCardAlt =>
      isDarkMode ? MashwarDarkPalette.surfaceAlt : AppColors.slateBg;
  Color get mwBorder =>
      isDarkMode ? MashwarDarkPalette.border : AppColors.slateBorder;
  Color get mwText => isDarkMode ? MashwarDarkPalette.textPrimary : AppColors.navy;
  Color get mwTextSecondary =>
      isDarkMode ? MashwarDarkPalette.textSecondary : AppColors.textSecondary;

  /// Brand teal used as ink (text or icon) on the current surface. Light keeps
  /// AppColors.teal; dark lifts it toward white so it clears 4.5:1 on
  /// MashwarDarkPalette.surface.
  Color get mwTealInk =>
      isDarkMode ? const Color(0xFF5FD3C6) : AppColors.teal;

  /// Shared gold treatment for attention chips: a tinted fill, a hairline
  /// border and a bright gold ink. Dark holds the label at 7.0:1 on the tint
  /// and 8.8:1 on the card; light keeps the existing cream fill with the
  /// amber ink already used for these chips.
  Color get mwGoldInk =>
      isDarkMode ? const Color(0xFFF7C055) : const Color(0xFF92400E);
  Color get mwGoldFill => isDarkMode
      ? AppColors.gold.withValues(alpha: 0.13)
      : const Color(0xFFFFFBEB);
  Color get mwGoldBorder => isDarkMode
      ? AppColors.gold.withValues(alpha: 0.30)
      : AppColors.gold.withValues(alpha: 0.45);

  /// Status inks for badges: light keeps the palette value, dark lifts it so
  /// the label reads on a 14% tint of the same hue.
  Color get mwDangerInk =>
      isDarkMode ? const Color(0xFFFCA5A5) : AppColors.danger;
  Color get mwInfoInk =>
      isDarkMode ? const Color(0xFF93C5FD) : AppColors.info;
  Color get mwPinkInk =>
      isDarkMode ? const Color(0xFFF9A8D4) : AppColors.ladiesPink;
  Color get mwSuccessInk =>
      isDarkMode ? const Color(0xFF6EE7B7) : AppColors.success;

  /// One shared status-pill treatment: a low-alpha tint of the status colour,
  /// a matching hairline, and the status ink on top.
  Color statusFill(Color accent) =>
      isDarkMode ? accent.withValues(alpha: 0.14) : accent.withValues(alpha: 0.10);
  Color statusBorder(Color accent) =>
      isDarkMode ? accent.withValues(alpha: 0.30) : accent.withValues(alpha: 0.22);
}
