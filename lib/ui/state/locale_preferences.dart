import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/l10n/app_l10n.dart';

typedef PersistAppLocale = Future<void> Function(Locale? locale);

const appLocalePreferenceKey = 'app.locale';

const supportedAppLocales = <Locale>[
  Locale('en'),
  Locale('ar'),
  Locale('de'),
  Locale('ru'),
];

final initialAppLocaleProvider = Provider<Locale?>((ref) => null);

final persistAppLocaleProvider = Provider<PersistAppLocale>(
  (ref) => (_) async {},
);

final appLocaleProvider =
    StateNotifierProvider<AppLocaleController, Locale?>((ref) {
  return AppLocaleController(
    initialLocale: ref.watch(initialAppLocaleProvider),
    persistLocale: ref.watch(persistAppLocaleProvider),
  );
});

Locale? localeFromPreference(String? value) {
  if (value == null || value.isEmpty || value == 'system') {
    return null;
  }
  final parts = value.split('_');
  if (parts.length == 1) {
    return Locale(parts.first);
  }
  return Locale(parts.first, parts[1]);
}

String localeToPreference(Locale? locale) {
  if (locale == null) {
    return 'system';
  }
  return locale.countryCode == null || locale.countryCode!.isEmpty
      ? locale.languageCode
      : '${locale.languageCode}_${locale.countryCode}';
}

String appLocaleLabel(BuildContext context, Locale? locale) {
  final l10n = appL10n(context);
  if (locale == null) {
    return l10n.languageSystemDefault;
  }
  return switch (locale.languageCode) {
    'en' => l10n.languageEnglish,
    'ar' => l10n.languageArabic,
    'de' => l10n.languageGerman,
    'ru' => l10n.languageRussian,
    _ => locale.languageCode,
  };
}

class AppLocaleController extends StateNotifier<Locale?> {
  AppLocaleController({
    required Locale? initialLocale,
    required PersistAppLocale persistLocale,
  })  : _persistLocale = persistLocale,
        super(initialLocale);

  final PersistAppLocale _persistLocale;

  Future<void> setLocale(Locale? locale) async {
    final current = state;
    if (current?.languageCode == locale?.languageCode &&
        current?.countryCode == locale?.countryCode) {
      return;
    }
    state = locale;
    await _persistLocale(locale);
  }
}
