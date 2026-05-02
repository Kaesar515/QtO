import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/theme/theme_provider.dart';

void main() {
  test('themeModeFromPreference falls back to dark', () {
    expect(themeModeFromPreference(null), ThemeMode.dark);
    expect(themeModeFromPreference('unknown'), ThemeMode.dark);
    expect(themeModeFromPreference('light'), ThemeMode.light);
    expect(themeModeFromPreference('dark'), ThemeMode.dark);
    expect(themeModeFromPreference('system'), ThemeMode.system);
  });

  test('theme mode provider persists user changes', () async {
    final persistedModes = <ThemeMode>[];
    final container = ProviderContainer(
      overrides: [
        initialThemeModeProvider.overrideWithValue(ThemeMode.light),
        persistThemeModeProvider.overrideWithValue((mode) async {
          persistedModes.add(mode);
        }),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.light);

    await container.read(themeModeProvider.notifier).setThemeMode(
          ThemeMode.system,
        );

    expect(container.read(themeModeProvider), ThemeMode.system);
    expect(persistedModes, <ThemeMode>[ThemeMode.system]);
  });
}
