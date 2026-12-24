import 'package:flutter/material.dart';

/// Typography factories — always pass [ColorScheme] for correct light/dark text.
abstract final class AppTypography {
  static TextStyle ui(ColorScheme c) => TextStyle(
    fontFamily: 'sans-serif',
    fontSize: 16,
    height: 24 / 16,
    color: c.onSurface,
  );

  static TextStyle uiMedium(ColorScheme c) =>
      ui(c).copyWith(fontWeight: FontWeight.w500);

  static TextStyle labelSm(ColorScheme c) => TextStyle(
    fontFamily: 'sans-serif',
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.05 * 12,
    color: c.onSurfaceVariant,
  );

  static TextStyle labelMd(ColorScheme c) => TextStyle(
    fontFamily: 'sans-serif',
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: c.onSurface,
  );

  static TextStyle headlineLg(ColorScheme c) => TextStyle(
    fontFamily: 'serif',
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w600,
    color: c.primary,
  );

  static TextStyle headlineMd(ColorScheme c) => TextStyle(
    fontFamily: 'serif',
    fontSize: 22,
    height: 30 / 22,
    fontWeight: FontWeight.w600,
    color: c.onSurface,
  );

  static TextStyle displayReading(ColorScheme c) => TextStyle(
    fontFamily: 'serif',
    fontSize: 28,
    height: 1.6,
    fontWeight: FontWeight.w700,
    color: c.onSurface,
  );

  static TextStyle bodyReading(ColorScheme c) => TextStyle(
    fontFamily: 'serif',
    fontSize: 20,
    height: 34 / 20,
    color: c.onSurface,
  );

  static TextStyle amharic(ColorScheme c) => TextStyle(
    fontFamily: 'sans-serif',
    fontSize: 16,
    height: 24 / 16,
    color: c.onSurface,
  );

  static TextTheme textTheme(ColorScheme c) => TextTheme(
    displayLarge: displayReading(c),
    headlineLarge: headlineLg(c),
    headlineMedium: headlineMd(c),
    headlineSmall: headlineMd(c).copyWith(fontSize: 20),
    titleLarge: headlineMd(c).copyWith(fontSize: 21),
    titleMedium: ui(
      c,
    ).copyWith(fontSize: 17, fontWeight: FontWeight.w600, height: 1.35),
    titleSmall: ui(
      c,
    ).copyWith(fontSize: 14, fontWeight: FontWeight.w600, height: 1.4),
    bodyLarge: ui(c),
    bodyMedium: ui(c).copyWith(fontSize: 15, height: 1.5),
    bodySmall: ui(
      c,
    ).copyWith(fontSize: 13, height: 1.4, color: c.onSurfaceVariant),
    labelLarge: labelMd(c),
    labelMedium: labelSm(c),
    labelSmall: labelSm(c),
  );
}

/// Convenient theme-aware text styles via [BuildContext.typo].
final class AppTypographyScope {
  const AppTypographyScope(this._c);

  final ColorScheme _c;

  TextStyle get ui => AppTypography.ui(_c);
  TextStyle get uiMedium => AppTypography.uiMedium(_c);
  TextStyle get labelSm => AppTypography.labelSm(_c);
  TextStyle get labelMd => AppTypography.labelMd(_c);
  TextStyle get headlineLg => AppTypography.headlineLg(_c);
  TextStyle get headlineMd => AppTypography.headlineMd(_c);
  TextStyle get displayReading => AppTypography.displayReading(_c);
  TextStyle get bodyReading => AppTypography.bodyReading(_c);
  TextStyle get amharic => AppTypography.amharic(_c);
}
