import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brutal_wallz/globals/themes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lightTheme and darkTheme text themes have bold font weight', () {
    for (final theme in [lightTheme, darkTheme]) {
      final textTheme = theme.textTheme;
      final styles = [
        textTheme.displayLarge,
        textTheme.displayMedium,
        textTheme.displaySmall,
        textTheme.headlineLarge,
        textTheme.headlineMedium,
        textTheme.headlineSmall,
        textTheme.titleLarge,
        textTheme.titleMedium,
        textTheme.titleSmall,
        textTheme.bodyLarge,
        textTheme.bodyMedium,
        textTheme.bodySmall,
        textTheme.labelLarge,
        textTheme.labelMedium,
        textTheme.labelSmall,
      ];

      for (final style in styles) {
        expect(style, isNotNull);
        expect(style!.fontWeight, equals(FontWeight.bold));
        expect(style.fontFamily, contains('Gabarito'));
      }
    }
  });

  test('lightTheme keeps default cream surface', () {
    expect(lightTheme.brightness, equals(Brightness.light));
    expect(lightTheme.scaffoldBackgroundColor, equals(const Color(0xFFF4F0E6)));
    expect(lightTheme.colorScheme.surface, equals(const Color(0xFFF4F0E6)));
  });

  test('buildDarkTheme returns fallback darkTheme when dynamicScheme is null',
      () {
    expect(buildDarkTheme(null), equals(darkTheme));
  });

  test('buildDarkTheme applies dynamic ColorScheme surfaces and primary', () {
    const dynamicScheme = ColorScheme.dark(
      surface: Color(0xFF101418),
      surfaceContainer: Color(0xFF1A2026),
      surfaceContainerHigh: Color(0xFF242B33),
      primary: Color(0xFF80CBC4),
      onPrimary: Color(0xFF003733),
    );

    final theme = buildDarkTheme(dynamicScheme);
    expect(theme.brightness, equals(Brightness.dark));
    expect(theme.scaffoldBackgroundColor, equals(const Color(0xFF101418)));
    expect(theme.cardColor, equals(const Color(0xFF242B33)));
    expect(theme.colorScheme.primary, equals(const Color(0xFF80CBC4)));
    expect(theme.colorScheme.outline, equals(const Color(0xFF80CBC4)));
    expect(theme.textTheme.bodyMedium!.fontWeight, equals(FontWeight.bold));
    expect(theme.textTheme.bodyMedium!.fontFamily, contains('Gabarito'));
  });
}
