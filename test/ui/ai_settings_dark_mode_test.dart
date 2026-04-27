import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dark theme keeps small AI settings text readable', () {
    final theme = AppTheme.darkTheme;
    final readableStyles = <TextStyle?>[
      theme.textTheme.bodySmall,
      theme.textTheme.labelSmall,
      theme.textTheme.labelMedium,
      theme.textTheme.labelLarge,
      theme.textTheme.titleSmall,
    ];

    for (final style in readableStyles) {
      expect(style?.color, isNotNull);
      expect(style!.color, isNot(Colors.black));
      expect(style.color, isNot(const Color(0xFF000000)));
    }
  });

  test('app theme uses bundled font families instead of runtime google fonts',
      () {
    final theme = AppTheme.darkTheme;

    expect(theme.textTheme.titleLarge?.fontFamily, AppTheme.headingFontFamily);
    expect(theme.textTheme.bodyMedium?.fontFamily, AppTheme.bodyFontFamily);
    expect(theme.textTheme.labelMedium?.fontFamily, AppTheme.bodyFontFamily);
  });
}
