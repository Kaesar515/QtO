import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/main_navigation.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';

import '../helpers/widget_test_harness.dart';

class _PlaceholderBranchScreen extends StatelessWidget {
  const _PlaceholderBranchScreen(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: ValueKey<String>('branch-$label'),
      color: Colors.blueGrey,
      child: Center(
        child: Text(label),
      ),
    );
  }
}

class _LooseRootBranchScreen extends StatelessWidget {
  const _LooseRootBranchScreen(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Material(
      child: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const SizedBox(height: 24),
                Expanded(
                  child: ColoredBox(
                    key: ValueKey<String>('loose-branch-$label'),
                    color: Colors.teal,
                    child: Center(
                      child: Text(label),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  Future<void> pumpNavigationShell(
    WidgetTester tester, {
    required Size size,
    required Locale locale,
    double textScale = 1,
    List<AiSuggestionEntry> suggestions = const <AiSuggestionEntry>[],
    Widget notesBody = const _PlaceholderBranchScreen('Notes branch'),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final router = GoRouter(
      initialLocation: '/notes',
      routes: <RouteBase>[
        GoRoute(
          path: '/inbox',
          builder: (context, state) => const MainNavigation(
            currentIndex: 0,
            body: _PlaceholderBranchScreen('Inbox branch'),
          ),
        ),
        GoRoute(
          path: '/tasks',
          builder: (context, state) => const MainNavigation(
            currentIndex: 1,
            body: _PlaceholderBranchScreen('Tasks branch'),
          ),
        ),
        GoRoute(
          path: '/notes',
          builder: (context, state) => MainNavigation(
            currentIndex: 2,
            body: notesBody,
          ),
        ),
        GoRoute(
          path: '/routine',
          builder: (context, state) => const MainNavigation(
            currentIndex: 3,
            body: _PlaceholderBranchScreen('Routine branch'),
          ),
        ),
        GoRoute(
          path: '/stats',
          builder: (context, state) => const MainNavigation(
            currentIndex: 4,
            body: _PlaceholderBranchScreen('Stats branch'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          pendingSuggestionsProvider.overrideWith(
            (ref) => Stream.value(suggestions),
          ),
          currentAiModelLabelProvider.overrideWithValue('Gemma 4 E2B'),
        ],
        child: MaterialApp.router(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          routerConfig: router,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            );
          },
        ),
      ),
    );
    await pumpTestFrames(tester);
  }

  testWidgets(
    'main navigation survives compact Russian width with larger text',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(320, 640),
        locale: const Locale('ru'),
        textScale: 1.6,
        suggestions: const <AiSuggestionEntry>[],
      );

      expect(find.text('ЗАМЕТКИ'), findsWidgets);

      await tester.tap(find.text('СТАТИСТИКА').last);
      await pumpTestFrames(tester);
      expect(find.text('Stats branch'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'main navigation centers the bottom bar on large tablet widths',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(1366, 1024),
        locale: const Locale('en'),
      );

      final navBarFinder = find.byType(BottomNavigationBar);
      final navBarSize = tester.getSize(navBarFinder);
      final navBarLeft = tester.getTopLeft(navBarFinder).dx;
      final branchSize = tester.getSize(find.byKey(const ValueKey<String>('branch-Notes branch')));

      expect(navBarSize.width, lessThan(1200));
      expect(navBarSize.height, lessThan(180));
      expect(navBarLeft, greaterThan(100));
      expect(branchSize.height, greaterThan(700));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'main navigation gives loose body roots real height on large screens',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(1366, 1024),
        locale: const Locale('en'),
        notesBody: const _LooseRootBranchScreen('Loose notes branch'),
      );

      final looseBranchSize = tester.getSize(
        find.byKey(const ValueKey<String>('loose-branch-Loose notes branch')),
      );

      expect(looseBranchSize.height, greaterThan(700));
      expect(tester.takeException(), isNull);
    },
  );
}
