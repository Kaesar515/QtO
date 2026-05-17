import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/note_list_query.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/stats_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/screens/notes_screen.dart';
import 'package:mind_flow/ui/screens/routine_screen.dart';
import 'package:mind_flow/ui/screens/settings_screen.dart';
import 'package:mind_flow/ui/screens/stats_screen.dart';
import 'package:mind_flow/ui/screens/tasks_screen.dart';
import 'package:mind_flow/ui/state/stats_preferences.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';

import '../helpers/widget_test_harness.dart';

final _sampleDashboard = StatsDashboardData(
  totalNotes: 14,
  notesThisWeek: 5,
  todayTasks: TodayTasksSummary(2, 3),
  totalTasksCompleted: 88,
  weeklyTaskCompletionRate: 0.6,
  topRoutineStreaks: <RoutineStreak>[
    RoutineStreak(
      title: 'Morning stretch',
      streakDays: 12,
      scheduleSummary: 'Daily',
      completionRate: 0.86,
    ),
  ],
  routine7Day: CompletionWindowSummary(
    completed: 5,
    expected: 7,
    label: '7 days',
  ),
  routine30Day: CompletionWindowSummary(
    completed: 21,
    expected: 30,
    label: '30 days',
  ),
  weeklyRoutineProgress: CompletionWindowSummary(
    completed: 5,
    expected: 7,
    label: 'This week',
  ),
  heatmap: <RoutineHeatmapCell>[
    RoutineHeatmapCell(
      date: DateTime(2026, 4, 20),
      completed: 1,
      expected: 1,
    ),
  ],
  weeklyTaskProductivity: TaskProductivitySummary(
    completed: 6,
    total: 10,
    overdue: 1,
  ),
  insights: <RoutineInsightLine>[
    RoutineInsightLine(
      kind: RoutineInsightKind.strongestRoutineDay,
      weekday: DateTime.tuesday,
      percent: 82,
    ),
  ],
  personalScore: PersonalScoreSummary(
    score: 82,
    routineRate: 71,
    taskRate: 60,
    tasksCompletedToday: 3,
  ),
);

Note? _noteForId(Iterable<Note> notes, int noteId) {
  for (final note in notes) {
    if (note.id == noteId) {
      return note;
    }
  }
  return null;
}

List<VisibleNoteRow> _visibleRowsForQuery(
  Iterable<Note> notes,
  NotesListQuery query,
) {
  final filtered = notes
      .where((note) => !note.isArchived && note.trashedAt == null)
      .toList(growable: false);
  switch (query.sortMode) {
    case NotesSortMode.modified:
      filtered.sort((a, b) {
        final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
        if (pinnedCompare != 0) {
          return pinnedCompare;
        }
        final updatedCompare = b.updatedAt.compareTo(a.updatedAt);
        if (updatedCompare != 0) {
          return updatedCompare;
        }
        return b.id.compareTo(a.id);
      });
      break;
    case NotesSortMode.created:
      filtered.sort((a, b) {
        final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
        if (pinnedCompare != 0) {
          return pinnedCompare;
        }
        final createdCompare = b.createdAt.compareTo(a.createdAt);
        if (createdCompare != 0) {
          return createdCompare;
        }
        return b.id.compareTo(a.id);
      });
      break;
    case NotesSortMode.manual:
      filtered.sort((a, b) {
        final pinnedCompare = (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
        if (pinnedCompare != 0) {
          return pinnedCompare;
        }
        final manualCompare = a.manualOrder.compareTo(b.manualOrder);
        if (manualCompare != 0) {
          return manualCompare;
        }
        return b.id.compareTo(a.id);
      });
      break;
  }
  return filtered
      .take(query.pageSize)
      .map((note) => VisibleNoteRow(
            id: note.id,
            title: note.title,
            originalText: note.originalText,
            refinedText: note.refinedText,
            tags: note.tags,
            aiStatus: note.aiStatus,
            colorIndex: note.colorIndex,
            isChecklist: note.isChecklist,
            isPinned: note.isPinned,
            manualOrder: note.manualOrder,
            createdAt: note.createdAt,
            updatedAt: note.updatedAt,
          ))
      .toList(growable: false);
}

void main() {
  Future<void> pumpAtSize(
    WidgetTester tester, {
    required Size size,
    required Widget child,
    List<Override> overrides = const <Override>[],
    Locale? locale,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          builder: (context, builtChild) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: builtChild!,
            );
          },
          home: child,
        ),
      ),
    );
    await pumpTestFrames(tester);
  }

  List<Override> buildNotesOverrides(List<Note> notes) {
    final repository =
        NotesRepository(AppDatabase.forTesting(NativeDatabase.memory()));
    addTearDown(() => repository.db.close());
    return <Override>[
      notesRepositoryProvider.overrideWithValue(repository),
      visibleNoteRowsProvider.overrideWith(
        (ref, query) => Stream.value(_visibleRowsForQuery(notes, query)),
      ),
      noteCardNoteStreamProvider.overrideWith(
        (ref, noteId) => Stream.value(_noteForId(notes, noteId)),
      ),
      noteAttachmentsProvider.overrideWith(
        (ref, noteId) => Stream.value(const <NoteAttachment>[]),
      ),
      pendingSuggestionCountsByNoteProvider.overrideWith(
        (ref) => Stream.value(const <int, int>{}),
      ),
      pendingSuggestionCountStreamProvider.overrideWith(
        (ref, noteId) => ref
            .watch(pendingSuggestionCountsByNoteProvider.stream)
            .map((counts) => counts[noteId] ?? 0),
      ),
      labelColorDefaultsProvider.overrideWith(
        (ref) => Stream.value(const <String, int>{}),
      ),
      pinnedLabelsProvider.overrideWith(
        (ref) => Stream.value(const <String>[]),
      ),
      aiNoteQueueStatusProvider.overrideWith(
        (ref) => Stream.value(
          const AiNoteQueueStatus(
            queuedCount: 0,
            activeCount: 0,
            maxQueuedCount: 6,
          ),
        ),
      ),
    ];
  }

  testWidgets('settings screen survives compact width', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(360, 800),
      overrides: [
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: const SettingsScreen(),
    );

    expect(find.text('Settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tasks screen survives compact width', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(360, 800),
      overrides: [
        tasksForSelectionProvider.overrideWith((ref) => Stream.value(const [])),
        allActiveTasksProvider.overrideWith((ref) => Stream.value(const [])),
        archivedTasksProvider.overrideWith((ref) => Stream.value(const [])),
        taskDayKeysProvider
            .overrideWith((ref) => Stream.value(const <String>{})),
      ],
      child: const TasksScreen(),
    );

    expect(find.text('Tasks'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('routine screen survives compact width', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(360, 800),
      overrides: [
        activeRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        archivedRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        selectedRoutineLogsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
      ],
      child: const RoutineScreen(),
    );

    expect(find.text('Routine'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats screen survives compact layout', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(360, 800),
      overrides: [
        statsDashboardProvider.overrideWith((ref) async => _sampleDashboard),
        initialShowPersonalScoreProvider.overrideWithValue(true),
      ],
      child: const StatsScreen(),
    );

    expect(find.text('Overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats screen survives wide layout', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(1024, 900),
      overrides: [
        statsDashboardProvider.overrideWith((ref) async => _sampleDashboard),
        initialShowPersonalScoreProvider.overrideWithValue(true),
      ],
      child: const StatsScreen(),
    );

    expect(find.text('Overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'notes screen survives small phone width with text scale pressure',
      (tester) async {
    final note = Note(
      id: 1,
      title: 'Very long planning note title for compact layout testing',
      originalText: 'Body text for responsive compact layout verification.',
      refinedText: 'Body text for responsive compact layout verification.',
      aiStatus: 'done',
      aiError: null,
      aiRevision: 0,
      aiPrimaryKind: null,
      aiPrimaryCategory: null,
      aiConfidence: null,
      aiIntentClass: null,
      aiDecisionReason: null,
      lastAiProcessedAt: null,
      createdAt: DateTime(2026, 4, 15, 12),
      updatedAt: DateTime(2026, 4, 15, 12),
      tags: 'planning,weekly,followup',
      manualOrder: 0,
      isPinned: false,
      isArchived: false,
      trashedAt: null,
      colorIndex: null,
      isChecklist: false,
    );

    await pumpAtSize(
      tester,
      size: const Size(320, 640),
      locale: const Locale('de'),
      textScale: 1.3,
      overrides: buildNotesOverrides(<Note>[note]),
      child: const Scaffold(
        endDrawer: Drawer(),
        body: NotesScreen(),
      ),
    );

    expect(find.byType(NotesScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tasks screen survives small phone width in Russian',
      (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(320, 640),
      locale: const Locale('ru'),
      textScale: 1.3,
      overrides: [
        tasksForSelectionProvider.overrideWith((ref) => Stream.value(const [])),
        allActiveTasksProvider.overrideWith((ref) => Stream.value(const [])),
        archivedTasksProvider.overrideWith((ref) => Stream.value(const [])),
        taskDayKeysProvider
            .overrideWith((ref) => Stream.value(const <String>{})),
      ],
      child: const TasksScreen(),
    );

    expect(find.byType(TasksScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('routine screen survives small phone width in Arabic',
      (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(320, 640),
      locale: const Locale('ar'),
      textScale: 1.3,
      overrides: [
        activeRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        archivedRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        selectedRoutineLogsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
      ],
      child: const RoutineScreen(),
    );

    expect(find.byType(RoutineScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings screen survives small phone width with larger text',
      (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(320, 640),
      locale: const Locale('ar'),
      textScale: 1.6,
      overrides: [
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: const SettingsScreen(),
    );

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats screen survives tablet width in German', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(720, 1024),
      locale: const Locale('de'),
      overrides: [
        statsDashboardProvider.overrideWith((ref) async => _sampleDashboard),
        initialShowPersonalScoreProvider.overrideWithValue(true),
      ],
      child: const StatsScreen(),
    );

    expect(find.byType(StatsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'stats screen survives small phone width in German with larger text',
    (tester) async {
      await pumpAtSize(
        tester,
        size: const Size(320, 640),
        locale: const Locale('de'),
        textScale: 1.6,
        overrides: <Override>[
          statsDashboardProvider.overrideWith((ref) async => _sampleDashboard),
          initialShowPersonalScoreProvider.overrideWithValue(true),
        ],
        child: const StatsScreen(),
      );

      expect(find.byType(StatsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tasks screen survives short landscape height in German',
      (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(640, 320),
      locale: const Locale('de'),
      textScale: 1.3,
      overrides: [
        tasksForSelectionProvider.overrideWith((ref) => Stream.value(const [])),
        allActiveTasksProvider.overrideWith((ref) => Stream.value(const [])),
        archivedTasksProvider.overrideWith((ref) => Stream.value(const [])),
        taskDayKeysProvider
            .overrideWith((ref) => Stream.value(const <String>{})),
      ],
      child: const TasksScreen(),
    );

    expect(find.byType(TasksScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('routine screen survives short landscape height in German',
      (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(640, 320),
      locale: const Locale('de'),
      textScale: 1.3,
      overrides: [
        activeRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        archivedRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        selectedRoutineLogsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
      ],
      child: const RoutineScreen(),
    );

    expect(find.byType(RoutineScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats screen survives short landscape height in German',
      (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(640, 320),
      locale: const Locale('de'),
      textScale: 1.3,
      overrides: [
        statsDashboardProvider.overrideWith((ref) async => _sampleDashboard),
        initialShowPersonalScoreProvider.overrideWithValue(true),
      ],
      child: const StatsScreen(),
    );

    expect(find.byType(StatsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notes screen survives short landscape height in German',
      (tester) async {
    final note = Note(
      id: 1,
      title: 'Very long planning note title for compact landscape testing',
      originalText: 'Body text for responsive landscape verification.',
      refinedText: 'Body text for responsive landscape verification.',
      aiStatus: 'done',
      aiError: null,
      aiRevision: 0,
      aiPrimaryKind: null,
      aiPrimaryCategory: null,
      aiConfidence: null,
      aiIntentClass: null,
      aiDecisionReason: null,
      lastAiProcessedAt: null,
      createdAt: DateTime(2026, 4, 15, 12),
      updatedAt: DateTime(2026, 4, 15, 12),
      tags: 'planung,woche,nachverfolgung',
      manualOrder: 0,
      isPinned: false,
      isArchived: false,
      trashedAt: null,
      colorIndex: null,
      isChecklist: false,
    );

    await pumpAtSize(
      tester,
      size: const Size(640, 320),
      locale: const Locale('de'),
      textScale: 1.3,
      overrides: buildNotesOverrides(<Note>[note]),
      child: const Scaffold(
        endDrawer: Drawer(),
        body: NotesScreen(),
      ),
    );

    expect(find.byType(NotesScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings screen survives short landscape height in Arabic',
      (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(640, 320),
      locale: const Locale('ar'),
      textScale: 1.3,
      overrides: [
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: const SettingsScreen(),
    );

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tasks header is inset on large tablet widths', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(1366, 1024),
      overrides: [
        tasksForSelectionProvider.overrideWith((ref) => Stream.value(const [])),
        allActiveTasksProvider.overrideWith((ref) => Stream.value(const [])),
        archivedTasksProvider.overrideWith((ref) => Stream.value(const [])),
        taskDayKeysProvider
            .overrideWith((ref) => Stream.value(const <String>{})),
      ],
      child: const TasksScreen(),
    );

    expect(tester.getTopLeft(find.text('Tasks')).dx, greaterThan(20));
    expect(tester.getTopLeft(find.text('Tasks')).dx, lessThan(50));
    expect(tester.takeException(), isNull);
  });

  testWidgets('routine header is inset on large tablet widths', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(1366, 1024),
      overrides: [
        activeRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        archivedRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        selectedRoutineLogsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
      ],
      child: const RoutineScreen(),
    );

    expect(tester.getTopLeft(find.text('Routine')).dx, greaterThan(20));
    expect(tester.getTopLeft(find.text('Routine')).dx, lessThan(50));
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats header is inset on large tablet widths', (tester) async {
    await pumpAtSize(
      tester,
      size: const Size(1366, 1024),
      overrides: [
        statsDashboardProvider.overrideWith((ref) async => _sampleDashboard),
        initialShowPersonalScoreProvider.overrideWithValue(true),
      ],
      child: const StatsScreen(),
    );

    expect(tester.getTopLeft(find.text('Overview')).dx, greaterThan(20));
    expect(tester.getTopLeft(find.text('Overview')).dx, lessThan(50));
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings sections are inset on large tablet widths', (
    tester,
  ) async {
    await pumpAtSize(
      tester,
      size: const Size(1366, 1024),
      overrides: [
        currentAiModelLabelProvider.overrideWith((ref) => 'Gemma 4 E2B'),
        aiRuntimeSelectionProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: const SettingsScreen(),
    );

    expect(tester.getTopLeft(find.text('APPEARANCE')).dx, greaterThan(20));
    expect(tester.getTopLeft(find.text('APPEARANCE')).dx, lessThan(50));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tasks header keeps the menu row beside the title on phone', (
    tester,
  ) async {
    await pumpAtSize(
      tester,
      size: const Size(360, 800),
      overrides: [
        tasksForSelectionProvider.overrideWith((ref) => Stream.value(const [])),
        allActiveTasksProvider.overrideWith((ref) => Stream.value(const [])),
        archivedTasksProvider.overrideWith((ref) => Stream.value(const [])),
        taskDayKeysProvider
            .overrideWith((ref) => Stream.value(const <String>{})),
      ],
      child: const TasksScreen(),
    );

    final titleBottom = tester.getBottomLeft(find.text('Tasks')).dy;
    final menuTop = tester.getTopLeft(find.byIcon(Icons.menu_rounded).last).dy;

    expect(menuTop, lessThan(titleBottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('routine header keeps the menu row beside the title on phone', (
    tester,
  ) async {
    await pumpAtSize(
      tester,
      size: const Size(360, 800),
      overrides: [
        activeRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        archivedRoutinesProvider.overrideWith((ref) => Stream.value(const [])),
        selectedRoutineLogsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
      ],
      child: const RoutineScreen(),
    );

    final titleBottom = tester.getBottomLeft(find.text('Routine')).dy;
    final menuTop = tester.getTopLeft(find.byIcon(Icons.menu_rounded).last).dy;

    expect(menuTop, lessThan(titleBottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats header keeps the menu button beside the title on phone', (
    tester,
  ) async {
    await pumpAtSize(
      tester,
      size: const Size(360, 800),
      overrides: [
        statsDashboardProvider.overrideWith((ref) async => _sampleDashboard),
        initialShowPersonalScoreProvider.overrideWithValue(true),
      ],
      child: const StatsScreen(),
    );

    final titleBottom = tester.getBottomLeft(find.text('Overview')).dy;
    final menuTop = tester.getTopLeft(find.byIcon(Icons.menu_rounded).last).dy;

    expect(menuTop, lessThan(titleBottom));
    expect(tester.takeException(), isNull);
  });
}
