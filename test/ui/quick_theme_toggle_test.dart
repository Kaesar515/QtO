import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/quick_theme_toggle.dart';

void main() {
  testWidgets('quick theme toggle flips between dark and light', (
    tester,
  ) async {
    ThemeMode mode = ThemeMode.dark;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return QuickThemeToggle(
                mode: mode,
                onChanged: (next) {
                  setState(() {
                    mode = next;
                  });
                },
              );
            },
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('quick-theme-toggle')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('quick-theme-toggle-switch')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('quick-theme-toggle-switch')));
    await tester.pumpAndSettle();

    expect(mode, ThemeMode.light);

    await tester.tap(find.byKey(const ValueKey('quick-theme-toggle-switch')));
    await tester.pumpAndSettle();

    expect(mode, ThemeMode.dark);
  });
}
