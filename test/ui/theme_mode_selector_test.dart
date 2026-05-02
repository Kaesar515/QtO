import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/theme/theme_provider.dart';
import 'package:mind_flow/ui/components/theme_mode_selector.dart';

void main() {
  testWidgets('theme mode selector shows inline options and updates mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                return Column(
                  children: [
                    ThemeModeSelector(
                      mode: ref.watch(themeModeProvider),
                      onChanged: (mode) => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(mode),
                    ),
                    Text(
                      ref.watch(themeModeProvider).name,
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('theme-mode-dark')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-mode-light')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-mode-system')), findsOneWidget);
    expect(find.text('dark'), findsOneWidget);

    await tester.tap(find.text('Light Mode'));
    await tester.pumpAndSettle();

    expect(find.text('light'), findsOneWidget);

    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();

    expect(find.text('dark'), findsOneWidget);
  });
}
