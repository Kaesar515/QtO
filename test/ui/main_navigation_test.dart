import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/diagnostics/ui_performance_diagnostics_flag.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/main_navigation.dart';
import 'package:mind_flow/ui/main_navigation_performance_probe.dart';
import 'package:mind_flow/ui/screens/inbox_screen.dart';
import 'package:mind_flow/ui/screens/trash_screen.dart';
import 'package:mind_flow/ui/screens/notes_screen_performance_probe.dart';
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

class _DirectionRecordingBranchScreen extends StatelessWidget {
  const _DirectionRecordingBranchScreen({
    required this.onBuild,
  });

  final ValueChanged<TextDirection> onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild(Directionality.of(context));
    return const ColoredBox(
      key: ValueKey<String>('direction-recording-branch'),
      color: Colors.indigo,
      child: SizedBox.expand(),
    );
  }
}

class _RecordingDiagnosticsService implements AppDiagnosticsService {
  final List<AppDiagnosticEventRecord> events = <AppDiagnosticEventRecord>[];

  @override
  Map<String, Object?>? get lastRecoveredDangerousOperation => null;

  @override
  Map<String, Object?>? get lastRecoveredAppSessionSnapshot => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> getCurrentLogPath() async => 'memory://main-nav-diagnostics.md';

  @override
  Future<void> logEvent({
    required String scope,
    required String event,
    String? message,
    Map<String, Object?>? data,
  }) async {
    events.add(
      AppDiagnosticEventRecord(
        timestamp: DateTime(2026, 5, 10, 23),
        scope: scope,
        event: event,
        data: data ?? const <String, Object?>{},
      ),
    );
  }

  @override
  Future<void> logError({
    required String scope,
    required String event,
    required Object error,
    StackTrace? stackTrace,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<String> exportCombinedLog() async => 'memory://main-nav-export.md';

  @override
  Future<void> clearTemporaryDiagnostics() async {}

  @override
  Future<void> beginDangerousOperation({
    required String operation,
    required String scope,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<void> endDangerousOperation() async {}

  @override
  Future<Map<String, Object?>?> recoverUnfinishedDangerousOperation() async =>
      null;

  @override
  Future<void> recordAppSessionSnapshot({
    required String phase,
    Map<String, Object?>? data,
  }) async {}

  @override
  Future<Map<String, Object?>?> recoverPreviousAppSessionSnapshot() async =>
      null;

  @override
  List<AppDiagnosticEventRecord> recentEvents({
    String? scope,
    String? event,
  }) {
    return events.where((record) {
      if (scope != null && record.scope != scope) {
        return false;
      }
      if (event != null && record.event != event) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }
}

class _FakeShellNavFrameSampler implements NotesFrameSampler {
  final List<NotesFrameSamplesListener> _listeners =
      <NotesFrameSamplesListener>[];

  @override
  void addListener(NotesFrameSamplesListener listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(NotesFrameSamplesListener listener) {
    _listeners.remove(listener);
  }

  void emit(List<NotesFrameSample> samples) {
    for (final listener in List<NotesFrameSamplesListener>.from(_listeners)) {
      listener(samples);
    }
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
    Stream<List<AiSuggestionEntry>>? suggestionsStream,
    Stream<int>? pendingCountStream,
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
          pendingSuggestionsProvider.overrideWith((ref) {
            return suggestionsStream ?? Stream.value(suggestions);
          }),
          pendingSuggestionCountProvider.overrideWith((ref) {
            return pendingCountStream ??
                (suggestionsStream?.map((items) => items.length) ??
                    Stream.value(suggestions.length));
          }),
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

      final navBarFinder =
          find.byKey(const ValueKey<String>('app-bottom-nav-bar'));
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
    'settings drawer keeps compact theme row and removes thermal/security shortcuts',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
      );

      openAppShellSettingsPanel();
      await pumpTestFrames(tester);

      expect(find.text('Theme'), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-theme-toggle')), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Data & Export'), findsOneWidget);
      expect(find.text('Settings'), findsWidgets);
      expect(find.text('Thermal & Performance'), findsNothing);
      expect(find.text('Security & Privacy'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'settings drawer trash opens the sectioned trash dialog',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
        overrides: <Override>[
          trashedNotesProvider
              .overrideWith((ref) => Stream.value(const <Note>[])),
          trashedTasksProvider
              .overrideWith((ref) => Stream.value(const <Task>[])),
          trashedRoutinesProvider.overrideWith(
            (ref) => Stream.value(const <RoutineItem>[]),
          ),
          trashedSuggestionsProvider.overrideWith(
            (ref) => Stream.value(const <AiSuggestionEntry>[]),
          ),
        ],
      );

      openAppShellSettingsPanel();
      await pumpTestFrames(tester);

      await tester.tap(find.text('Trash').first);
      await pumpTestFrames(tester);

      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('Tasks'), findsOneWidget);
      expect(find.text('Routines'), findsOneWidget);
      expect(find.text('Suggestions'), findsOneWidget);
      expect(find.textContaining('30 days'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'android back closes the open settings drawer before the app shell pops',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
      );

      openAppShellSettingsPanel();
      await pumpTestFrames(tester);
      expect(find.text('Theme'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await pumpTestFrames(tester);

      expect(find.text('Theme'), findsNothing);
      expect(find.byKey(const ValueKey<String>('branch-Notes branch')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'arabic locale keeps the settings drawer on the right and closes it with back',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('ar'),
      );

      openAppShellSettingsPanel();
      await pumpTestFrames(tester);

      final toggleFinder = find.byKey(const ValueKey('drawer-theme-toggle'));
      expect(toggleFinder, findsOneWidget);
      expect(tester.getTopLeft(toggleFinder).dx, greaterThan(320));

      await tester.binding.handlePopRoute();
      await pumpTestFrames(tester);

      expect(toggleFinder, findsNothing);
      expect(
        find.byKey(const ValueKey<String>('branch-Notes branch')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'arabic locale keeps branch layout direction aligned with the english shell',
    (tester) async {
      TextDirection? recordedDirection;

      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('ar'),
        notesBody: _DirectionRecordingBranchScreen(
          onBuild: (direction) => recordedDirection = direction,
        ),
      );

      expect(recordedDirection, TextDirection.ltr);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'bottom bar logs performance diagnostics for tab switches',
    (tester) async {
      final diagnostics = _RecordingDiagnosticsService();
      final frameSampler = _FakeShellNavFrameSampler();

      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
        overrides: <Override>[
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          shellNavFrameSamplerProvider.overrideWithValue(frameSampler),
          uiPerformanceDiagnosticsEnabledProvider.overrideWithValue(true),
        ],
      );

      await tester.tap(find.text('TASKS').last);
      await tester.pump();
      frameSampler.emit(const <NotesFrameSample>[
        NotesFrameSample(
          buildDuration: Duration(milliseconds: 6),
          rasterDuration: Duration(milliseconds: 5),
          totalSpan: Duration(milliseconds: 14),
        ),
        NotesFrameSample(
          buildDuration: Duration(milliseconds: 13),
          rasterDuration: Duration(milliseconds: 12),
          totalSpan: Duration(milliseconds: 28),
        ),
      ]);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      final events = diagnostics.recentEvents(
        scope: 'ui.shell_nav',
        event: 'bottom_bar_performance_window',
      );
      expect(events, isNotEmpty);

      final data = events.last.data;
      expect(data['interaction'], 'tab_switch_2_to_1');
      expect(data['frameSampleCount'], 2);
      expect(data['framesOver16ms'], 1);
      expect(data['maxFrameMs'], 28);
    },
  );

  testWidgets(
    'bottom bar badge can use lightweight pending count stream',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
        suggestions: const <AiSuggestionEntry>[],
        pendingCountStream: Stream<int>.value(7),
      );

      expect(find.text('7'), findsOneWidget);
    },
  );

  testWidgets(
    'pending badge count changes rebuild the badge subtree without rebuilding the inbox nav button',
    (tester) async {
      final diagnostics = _RecordingDiagnosticsService();
      final pendingCounts = StreamController<int>.broadcast();
      addTearDown(pendingCounts.close);

      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
        suggestions: const <AiSuggestionEntry>[],
        pendingCountStream: (() async* {
          yield 0;
          yield* pendingCounts.stream;
        })(),
        overrides: <Override>[
          appDiagnosticsServiceProvider.overrideWithValue(diagnostics),
          uiPerformanceDiagnosticsEnabledProvider.overrideWithValue(true),
        ],
      );

      pendingCounts.add(3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('3'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      final events = diagnostics.recentEvents(
        scope: 'ui.shell_nav',
        event: 'bottom_bar_performance_window',
      );
      expect(events, isNotEmpty);

      final data = events.last.data;
      expect(data['interaction'], 'pending_badge_0_to_3');
      expect(data['inboxNavBuilds'], 0);
      expect(data['inboxBadgeBuilds'], 1);
      expect(data['pendingCount'], 3);
    },
  );

  testWidgets(
    'bottom bar press feedback uses a circular highlight',
    (tester) async {
      await pumpNavigationShell(
        tester,
        size: const Size(800, 1280),
        locale: const Locale('en'),
      );

      final inkResponse = tester.widget<InkResponse>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('app-bottom-nav-button-0')),
          matching: find.byType(InkResponse),
        ),
      );

      expect(inkResponse.highlightShape, BoxShape.circle);
      expect(inkResponse.radius, 30);
    },
  );

}
