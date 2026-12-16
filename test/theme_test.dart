import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brutal_wallz/globals/themes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lightTheme text theme has bold font weight', () {
    final textTheme = lightTheme.textTheme;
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
  });

  test('lightTheme keeps default cream surface', () {
    expect(lightTheme.brightness, equals(Brightness.light));
    expect(lightTheme.scaffoldBackgroundColor, equals(const Color(0xFFF4F0E6)));
    expect(lightTheme.colorScheme.surface, equals(const Color(0xFFF4F0E6)));
  });
}
