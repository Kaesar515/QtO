import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/main_navigation.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/state/app_shell_controller.dart';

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

class _RetainedNotesBranchScreen extends StatefulWidget {
  const _RetainedNotesBranchScreen();

  @override
  State<_RetainedNotesBranchScreen> createState() =>
      _RetainedNotesBranchScreenState();
}

class _RetainedNotesBranchScreenState extends State<_RetainedNotesBranchScreen> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: Center(
        child: SizedBox(
          width: 260,
          child: TextField(
            key: const ValueKey<String>('retained-notes-field'),
            controller: _controller,
          ),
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
    List<Override> overrides = const <Override>[],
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
          path: '/settings',
          builder: (context, state) =>
              const _PlaceholderBranchScreen('Settings route'),
        ),
        GoRoute(
          path: '/settings/ai',
          builder: (context, state) =>
              const _PlaceholderBranchScreen('AI settings route'),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) => MainNavigation(
            navigationShell: navigationShell,
          ),
          branches: <StatefulShellBranch>[
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/inbox',
                  builder: (context, state) =>
                      const _PlaceholderBranchScreen('Inbox branch'),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/tasks',
                  builder: (context, state) =>
                      const _PlaceholderBranchScreen('Tasks branch'),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/notes',
                  builder: (context, state) => notesBody,
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/routine',
                  builder: (context, state) =>
                      const _PlaceholderBranchScreen('Routine branch'),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/stats',
                  builder: (context, state) =>
                      const _PlaceholderBranchScreen('Stats branch'),
                ),
              ],
            ),
          ],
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
          ...overrides,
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

  testWidgets(
    'main navigation keeps tab state alive across bottom-nav switches',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
        notesBody: const _RetainedNotesBranchScreen(),
      );

      await tester.enterText(
        find.byKey(const ValueKey<String>('retained-notes-field')),
        'kept alive',
      );
      await pumpTestFrames(tester);

      await tester.tap(find.text('TASKS').last);
      await pumpTestFrames(tester);
      expect(find.text('Tasks branch'), findsOneWidget);

      await tester.tap(find.text('NOTES').last);
      await pumpTestFrames(tester);

      expect(find.text('kept alive'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'settings drawer keeps Security and adds Thermal & Performance shortcut',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
        overrides: <Override>[
          aiCoolingStatusProvider.overrideWith(
            (ref) => const AiCoolingStatus(
              kind: AiCoolingStatusKind.hot,
              label: 'Cooling down',
              message: 'Device hot.',
            ),
          ),
          aiRuntimeControlStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiRuntimeControlStatus(
                residency: AiRuntimeResidency.loaded,
                backgroundQueuePaused: false,
              ),
            ),
          ),
        ],
      );

      openAppShellSettingsPanel();
      await pumpTestFrames(tester);

      expect(find.text('Thermal & Performance'), findsOneWidget);
      expect(find.text('Security & Privacy'), findsOneWidget);
      expect(find.text('Cooling down'), findsOneWidget);

      await tapVisible(tester, find.text('Thermal & Performance'));
      await pumpTestFrames(tester);

      expect(find.text('AI settings route'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
