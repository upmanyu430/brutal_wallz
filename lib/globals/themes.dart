import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Neo-brutalist light theme configuration.
/// Uses an off-white/cream paper background (`0xFFF4F0E6`) and bold geometric
/// typography ([GoogleFonts.gabarito]).
final ThemeData lightTheme = ThemeData(
  scaffoldBackgroundColor: const Color(0xFFF4F0E6),
  colorScheme: const ColorScheme.light(
    surface: Color(0xFFF4F0E6),
  ),
  fontFamily: GoogleFonts.gabarito().fontFamily,
  textTheme: _makeBold(GoogleFonts.gabaritoTextTheme()),
);

/// Neo-brutalist dark theme configuration (static fallback).
/// Pairs dark background tones with high-contrast [GoogleFonts.gabarito] typography.
final ThemeData darkTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: const Color(0xFF121214),
  colorScheme: const ColorScheme.dark(
    surface: Color(0xFF121214),
    surfaceContainer: Color(0xFF1E1E24),
    surfaceContainerHigh: Color(0xFF202026),
    surfaceContainerHighest: Color(0xFF33333A),
    onSurface: Colors.white,
    onSurfaceVariant: Color(0xFFA1A1AA),
    primary: Color(0xFFFACC15),
    onPrimary: Colors.black,
    secondary: Color(0xFF4ADE80),
    outline: Colors.white70,
  ),
  cardColor: const Color(0xFF1E1E24),
  fontFamily: GoogleFonts.gabarito().fontFamily,
  textTheme: _makeBold(
      GoogleFonts.gabaritoTextTheme(ThemeData.dark().textTheme)),
);

/// Builds the dark [ThemeData] using OS Material You [dynamicScheme] when
/// available, or falls back to the static neo-brutalist [darkTheme].
ThemeData buildDarkTheme([ColorScheme? dynamicScheme]) {
  if (dynamicScheme == null) return darkTheme;

  final scheme = dynamicScheme.copyWith(
    brightness: Brightness.dark,
    outline: dynamicScheme.primary,
  );
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: scheme.surface,
    cardColor: scheme.surfaceContainerHigh,
    colorScheme: scheme,
    fontFamily: GoogleFonts.gabarito().fontFamily,
    textTheme: _makeBold(
        GoogleFonts.gabaritoTextTheme(ThemeData.dark().textTheme)),
  );
}

TextTheme _makeBold(TextTheme textTheme) {
  return textTheme.copyWith(
    displayLarge: textTheme.displayLarge?.copyWith(fontWeight: FontWeight.bold),
    displayMedium:
        textTheme.displayMedium?.copyWith(fontWeight: FontWeight.bold),
    displaySmall: textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
    headlineLarge:
        textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.bold),
    headlineMedium:
        textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
    headlineSmall:
        textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
    titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
    titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    titleSmall: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    bodyLarge: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
    bodyMedium: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
    bodySmall: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
    labelLarge: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
    labelMedium: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
    labelSmall: textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
  );
}
