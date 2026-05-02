import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/main.dart';
import 'package:mind_flow/ui/state/locale_preferences.dart';

void main() {
  test('localeFromPreference decodes saved values', () {
    expect(localeFromPreference(null), isNull);
    expect(localeFromPreference('system'), isNull);
    expect(localeFromPreference('en'), const Locale('en'));
    expect(localeFromPreference('ar'), const Locale('ar'));
    expect(localeFromPreference('de_DE'), const Locale('de', 'DE'));
  });

  test('app locale provider persists user changes', () async {
    final persisted = <Locale?>[];
    final container = ProviderContainer(
      overrides: [
        initialAppLocaleProvider.overrideWithValue(const Locale('en')),
        persistAppLocaleProvider.overrideWithValue((locale) async {
          persisted.add(locale);
        }),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(appLocaleProvider), const Locale('en'));

    await container.read(appLocaleProvider.notifier).setLocale(
          const Locale('de'),
        );
    await container.read(appLocaleProvider.notifier).setLocale(null);

    expect(container.read(appLocaleProvider), isNull);
    expect(
      persisted,
      <Locale?>[
        const Locale('de'),
        null,
      ],
    );
  });

  testWidgets('app shell direction stays ltr for arabic locale', (
    tester,
  ) async {
    TextDirection? direction;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: buildFixedAppShellDirection,
        home: Builder(
          builder: (context) {
            direction = Directionality.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(direction, TextDirection.ltr);
  });
}
