import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

typedef PersistThemeMode = Future<void> Function(ThemeMode mode);

const themePreferenceKey = 'app.theme_mode';

ThemeMode themeModeFromPreference(String? value) {
  return switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => ThemeMode.dark,
  };
}

String themeModeToPreference(ThemeMode mode) {
  return mode.name;
}

final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.dark);

final persistThemeModeProvider = Provider<PersistThemeMode>(
  (ref) => (_) async {},
);

/// Stores the user's theme mode preference.
/// Defaults to dark mode as the master design.
final themeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>((ref) {
  return ThemeModeController(
    initialMode: ref.watch(initialThemeModeProvider),
    persistThemeMode: ref.watch(persistThemeModeProvider),
  );
});

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController({
    required ThemeMode initialMode,
    required PersistThemeMode persistThemeMode,
  })  : _persistThemeMode = persistThemeMode,
        super(initialMode);

  final PersistThemeMode _persistThemeMode;

  Future<void> setThemeMode(ThemeMode mode) async {
    if (state == mode) {
      return;
    }
    state = mode;
    await _persistThemeMode(mode);
  }
}
