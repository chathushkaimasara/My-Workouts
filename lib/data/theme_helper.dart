import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';

/// Fallback seed color when Android dynamic wallpaper colors are unavailable
/// (for example on Android < 12, desktop builds, or headless tests).
const Color kDefaultMaterialYouSeed = Color(0xFF6750A4);

/// Normalizes a [dynamicScheme] returned by `dynamic_color` into a complete
/// Material 3 [ColorScheme] with distinct tonal `surfaceContainer*` steps.
///
/// Android `dynamic_color` palettes frequently omit or flatten the newer
/// Material 3 container roles (`surfaceContainerLowest`..`Highest`), causing
/// Flutter's `ColorScheme` to fall them back to `surface` so cards, calendar
/// tiles, and progress tracks blend flatly into the background.
ColorScheme normalizeMaterialYouScheme({
  required ColorScheme? dynamicScheme,
  required Brightness brightness,
  Color fallbackSeed = kDefaultMaterialYouSeed,
}) {
  final ColorScheme? harmonized = dynamicScheme?.harmonized();
  final Color seed = harmonized?.primary ?? fallbackSeed;

  // Generate complete Material 3 HCT surface/neutral/outline container ramps.
  final ColorScheme seeded = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
  );

  final bool isDark = brightness == Brightness.dark;

  // Step up container tonal separation slightly in dark & light so elevated
  // cards, calendar pills, and timer tracks never vanish into the canvas.
  final Color surface = seeded.surface;
  final Color surfaceContainerLowest = seeded.surfaceContainerLowest;
  final Color surfaceContainerLow = Color.lerp(
    seeded.surfaceContainerLow,
    seeded.surfaceContainer,
    isDark ? 0.55 : 0.45,
  )!;
  final Color surfaceContainer = Color.lerp(
    seeded.surfaceContainer,
    seeded.surfaceContainerHigh,
    isDark ? 0.42 : 0.35,
  )!;
  final Color surfaceContainerHigh = Color.lerp(
    seeded.surfaceContainerHigh,
    seeded.surfaceContainerHighest,
    0.30,
  )!;
  final Color surfaceContainerHighest = seeded.surfaceContainerHighest;

  if (harmonized == null) {
    return seeded.copyWith(
      surface: surface,
      surfaceContainerLowest: surfaceContainerLowest,
      surfaceContainerLow: surfaceContainerLow,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh,
      surfaceContainerHighest: surfaceContainerHighest,
    );
  }

  // Keep authentic wallpaper-derived accent roles while supplying full M3
  // tonal surface contrast and readable onSurface / outline roles.
  return seeded.copyWith(
    primary: harmonized.primary,
    onPrimary: harmonized.onPrimary,
    primaryContainer: harmonized.primaryContainer,
    onPrimaryContainer: harmonized.onPrimaryContainer,
    secondary: harmonized.secondary,
    onSecondary: harmonized.onSecondary,
    secondaryContainer: harmonized.secondaryContainer,
    onSecondaryContainer: harmonized.onSecondaryContainer,
    tertiary: harmonized.tertiary,
    onTertiary: harmonized.onTertiary,
    tertiaryContainer: harmonized.tertiaryContainer,
    onTertiaryContainer: harmonized.onTertiaryContainer,
    error: harmonized.error,
    onError: harmonized.onError,
    errorContainer: harmonized.errorContainer,
    onErrorContainer: harmonized.onErrorContainer,
    inversePrimary: harmonized.inversePrimary,
    surfaceTint: harmonized.primary,
    surface: surface,
    surfaceContainerLowest: surfaceContainerLowest,
    surfaceContainerLow: surfaceContainerLow,
    surfaceContainer: surfaceContainer,
    surfaceContainerHigh: surfaceContainerHigh,
    surfaceContainerHighest: surfaceContainerHighest,
  );
}
