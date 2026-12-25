import 'package:flutter/material.dart';

/// Warm Sepia & Espresso palette — use [ColorScheme] + [SacredThemeExtension] in UI.
abstract final class AppColors {
  // Brand (shared)
  static const Color primary = Color(0xFF3E2C23);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFEAE0D5);
  static const Color onPrimaryContainer = Color(0xFF241812);
  static const Color secondary = Color(0xFF8C6239);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFF3E4D2);
  static const Color onSecondaryContainer = Color(0xFF4A3118);
  static const Color gold = Color(0xFFD4AF37);
  static const Color tertiary = Color(0xFF352D28);
  static const Color onTertiary = Color(0xFFFFFFFF);

  // Light surfaces
  static const Color background = Color(0xFFF6F2EB);
  static const Color onBackground = Color(0xFF1F1A17);
  static const Color surface = Color(0xFFFDFBF7);
  static const Color onSurface = Color(0xFF1F1A17);
  static const Color onSurfaceVariant = Color(0xFF665B53);
  static const Color surfaceContainerLow = Color(0xFFFAF7F2);
  static const Color surfaceContainerHighest = Color(0xFFE2D9CA);
  static const Color outline = Color(0xFF7D7269);
  static const Color outlineVariant = Color(0xFFD1C7B9);

  // Dark surfaces
  static const Color darkBackground = Color(0xFF171412);
  static const Color darkSurface = Color(0xFF221D1A);
  static const Color darkOnSurface = Color(0xFFEDE7DF);
  static const Color darkOnSurfaceVariant = Color(0xFFB8AEA6);
  static const Color darkSurfaceContainerLow = Color(0xFF28221F);
  static const Color darkSurfaceContainerHighest = Color(0xFF3E352F);
  static const Color darkPrimary = Color(0xFFD8C3A5);
  static const Color darkOnPrimary = Color(0xFF2A1E15);
  static const Color darkPrimaryContainer = Color(0xFF4A3728);
  static const Color darkOnPrimaryContainer = Color(0xFFF2E4D1);
  static const Color darkSecondary = Color(0xFFDFB982);
  static const Color darkOnSecondary = Color(0xFF38260E);
  static const Color darkSecondaryContainer = Color(0xFF5A4120);
  static const Color darkOnSecondaryContainer = Color(0xFFF6E3C3);
  static const Color darkOutline = Color(0xFF6E635B);
  static const Color darkOutlineVariant = Color(0xFF4A413B);

  // Semantic
  static const Color error = Color(0xFF9B2C2C);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color darkError = Color(0xFFF2B8B5);
  static const Color darkOnError = Color(0xFF601410);

  // Legacy aliases
  static const Color lightBackground = background;
  static const Color cardLight = surface;
  static const Color cardDark = darkSurface;

  static ColorScheme get lightScheme => const ColorScheme(
    brightness: Brightness.light,
    primary: primary,
    onPrimary: onPrimary,
    primaryContainer: primaryContainer,
    onPrimaryContainer: onPrimaryContainer,
    secondary: secondary,
    onSecondary: onSecondary,
    secondaryContainer: secondaryContainer,
    onSecondaryContainer: onSecondaryContainer,
    tertiary: tertiary,
    onTertiary: onTertiary,
    error: error,
    onError: onError,
    surface: surface,
    onSurface: onSurface,
    onSurfaceVariant: onSurfaceVariant,
    outline: outline,
    outlineVariant: outlineVariant,
    surfaceContainerLow: surfaceContainerLow,
    surfaceContainer: Color(0xFFEDE6DA),
    surfaceContainerHigh: Color(0xFFE6DDD0),
    surfaceContainerLowest: surface,
    surfaceContainerHighest: surfaceContainerHighest,
  );

  static ColorScheme get darkScheme => const ColorScheme(
    brightness: Brightness.dark,
    primary: darkPrimary,
    onPrimary: darkOnPrimary,
    primaryContainer: darkPrimaryContainer,
    onPrimaryContainer: darkOnPrimaryContainer,
    secondary: darkSecondary,
    onSecondary: darkOnSecondary,
    secondaryContainer: darkSecondaryContainer,
    onSecondaryContainer: darkOnSecondaryContainer,
    tertiary: Color(0xFFB3A69B),
    onTertiary: darkBackground,
    error: darkError,
    onError: darkOnError,
    surface: darkSurface,
    onSurface: darkOnSurface,
    onSurfaceVariant: darkOnSurfaceVariant,
    outline: darkOutline,
    outlineVariant: darkOutlineVariant,
    surfaceContainerLow: darkSurfaceContainerLow,
    surfaceContainer: Color(0xFF302924),
    surfaceContainerHigh: Color(0xFF372F2A),
    surfaceContainerLowest: darkBackground,
    surfaceContainerHighest: darkSurfaceContainerHighest,
  );
}
