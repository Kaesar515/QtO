import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';
import 'package:drift/native.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';

import '../helpers/widget_test_harness.dart';

class _RecordingAiRepository extends AiRepository {
  _RecordingAiRepository(super.db);

  final List<List<int>> rejectedCalls = <List<int>>[];
  final List<List<int>> trashedCalls = <List<int>>[];

  @override
  Future<void> rejectSuggestions(Iterable<int> suggestionIds) async {
    rejectedCalls.add(List<int>.from(suggestionIds));
  }

  @override
  Future<void> trashSuggestions(
    Iterable<int> suggestionIds, {
    DateTime? now,
  }) async {
    trashedCalls.add(List<int>.from(suggestionIds));
  }
}

class _RecordingSuggestionExecutor extends AiSuggestionExecutor {
  _RecordingSuggestionExecutor(AppDatabase db)
      : appliedSuggestionIds = <int>[],
        super(
          aiRepository: AiRepository(db),
          tasksRepository: TasksRepository(db),
          routinesRepository: RoutinesRepository(db),
          notesRepository: NotesRepository(db),
          calendarHandoffService: const CalendarHandoffService(),
        );

  final List<int> appliedSuggestionIds;

  @override
  Future<SuggestionExecutionResult> applySuggestion(
    AiSuggestionEntry suggestion,
  ) async {
    appliedSuggestionIds.add(suggestion.id);
    return const SuggestionExecutionResult(
      applied: true,
      message: 'Applied.',
    );
  }
}

void main() {
  testWidgets('AiNoteReviewSheet localizes review strings in Arabic',
      (tester) async {
    final note = _testNote(
      id: 90,
      title: 'Arabic review note',
      originalText: 'messy note text',
      refinedText: 'Clean note text.',
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(id: 1, sourceNoteId: note.id, title: 'Buy milk'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    expect(
      find.byKey(const ValueKey('ai-note-review-report')),
      findsOneWidget,
    );

    expect(find.text('مراجعة الكل'), findsOneWidget);
    expect(find.text('نص منقح'), findsOneWidget);
    expect(find.text('Review all'), findsNothing);
    expect(find.byTooltip('عرض النص الأصلي'), findsOneWidget);

    await cleanupWidgetTest(tester);
  });

  testWidgets(
    'AiNoteReviewSheet localizes default label suggestion titles and chips in Arabic',
    (tester) async {
      final note = _testNote(
        id: 91,
        title: 'Arabic label note',
        originalText: 'project review',
        refinedText: 'Project review.',
      );
      final suggestions = <AiSuggestionEntry>[
        _testSuggestion(
          id: 11,
          sourceNoteId: note.id,
          title: 'Work',
          kind: 'label',
          category: 'work',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            noteSuggestionsProvider(
              (noteId: note.id, noteRevision: note.aiRevision),
            ).overrideWith((ref) => Stream.value(suggestions)),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: AiNoteReviewSheet(note: note),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);

      expect(find.text('عمل'), findsWidgets);
      expect(find.text('Work'), findsNothing);

      await cleanupWidgetTest(tester);
    },
  );

  testWidgets('AiNoteReviewSheet shows refined text by default',
      (tester) async {
    final note = _testNote(
      id: 1,
      title: 'Lecture note',
      originalText: 'meet prof maybe tuesday',
      refinedText: 'Meet the professor on Tuesday.',
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(
        id: 1,
        sourceNoteId: note.id,
        title: 'Ask the professor about the project',
        details: 'Suggested from the refined note',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    expect(find.text('Refined note'), findsOneWidget);
    expect(find.text('Meet the professor on Tuesday.'), findsOneWidget);
    expect(find.text('meet prof maybe tuesday'), findsNothing);
    expect(find.byTooltip('Show original note'), findsOneWidget);

    await tester.tap(find.byTooltip('Show original note'));
    await pumpTestFrames(tester);

    expect(find.text('Original note'), findsOneWidget);
    expect(find.text('meet prof maybe tuesday'), findsOneWidget);

    await cleanupWidgetTest(tester);
  });

  testWidgets(
      'AiNoteReviewSheet shows cooling status instead of working while blocked',
      (tester) async {
    final note = _testNote(
      id: 91,
      title: 'Cooling review note',
      originalText: 'messy note text',
      refinedText: 'Clean note text.',
      aiStatus: AiNoteStatus.processing,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(const <AiSuggestionEntry>[])),
          aiThermalGuardStateProvider.overrideWith(
            (ref) => Stream.value(
              AiThermalGuardState(
                snapshot: const DeviceThermalSnapshot(
                  level: DeviceThermalLevel.hot,
                  batteryTempC: 43.0,
                  source: 'android',
                  supportsNativeThermal: true,
                  thermalStatus: 3,
                  thermalStatusName: 'severe',
                ),
                cooldownLevel: DeviceThermalLevel.hot,
                blockedUntil: DateTime(2026, 5, 9, 12, 2),
              ),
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
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    expect(find.text('Cooling down'), findsWidgets);
    expect(find.text('AI is working on this note'), findsNothing);

    await cleanupWidgetTest(tester);
  });

  testWidgets(
      'AiNoteReviewSheet does not show unloaded status while note work is active',
      (tester) async {
    final note = _testNote(
      id: 191,
      title: 'Review active note',
      originalText: 'messy note text',
      refinedText: 'Clean note text.',
      aiStatus: AiNoteStatus.processing,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(const <AiSuggestionEntry>[])),
          aiNoteQueueStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiNoteQueueStatus(
                queuedCount: 0,
                activeCount: 1,
                maxQueuedCount: 32,
                activeNoteId: 191,
                activeStage: 'extract_actions',
              ),
            ),
          ),
          aiRuntimeWorkStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiWorkSchedulerStatus(
                parallelSupported: false,
                activeWorkTypes: <AiWorkType>[AiWorkType.noteRefine],
                pendingInteractive: 0,
                pendingBackground: 0,
                pendingMaintenance: 0,
                backgroundPausedForInteractive: false,
                backgroundManuallyPaused: false,
              ),
            ),
          ),
          aiRuntimeControlStatusProvider.overrideWith(
            (ref) => Stream.value(
              const AiRuntimeControlStatus(
                residency: AiRuntimeResidency.unloaded,
                backgroundQueuePaused: false,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    expect(find.text('AI unloaded'), findsNothing);
    expect(find.text('AI is working on this note'), findsOneWidget);

    await cleanupWidgetTest(tester);
  });

  testWidgets('AiNoteReviewSheet shows all suggestions in a scrollable list',
      (tester) async {
    final note = _testNote(
      id: 2,
      title: 'Planning note',
      originalText: 'messy',
      refinedText: 'Planning note',
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(id: 1, sourceNoteId: note.id, title: 'First suggestion'),
      _testSuggestion(id: 2, sourceNoteId: note.id, title: 'Second suggestion'),
      _testSuggestion(id: 3, sourceNoteId: note.id, title: 'Third suggestion'),
      _testSuggestion(id: 4, sourceNoteId: note.id, title: 'Fourth suggestion'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    expect(find.textContaining('Show more'), findsNothing);
    expect(find.textContaining('Show fewer'), findsNothing);
    expect(find.byType(Scrollable), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Fourth suggestion'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await pumpTestFrames(tester);

    expect(find.text('Fourth suggestion'), findsOneWidget);

    await cleanupWidgetTest(tester);
  });

  testWidgets('AiNoteReviewSheet attaches provided sheet scroll controller', (
    tester,
  ) async {
    final note = _testNote(
      id: 204,
      title: 'Controller note',
      originalText: 'messy',
      refinedText: 'clean',
    );
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(const <AiSuggestionEntry>[])),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(
              note: note,
              scrollController: controller,
            ),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    final scrollView = tester.widget<CustomScrollView>(
      find.byType(CustomScrollView).first,
    );
    expect(scrollView.controller, same(controller));
    expect(find.byType(SingleChildScrollView), findsNothing);

    await cleanupWidgetTest(tester);
  });

  testWidgets('AiNoteReviewSheet select all enables bulk action buttons',
      (tester) async {
    final note = _testNote(
      id: 22,
      title: 'Review note',
      originalText: 'buy milk and bread',
      refinedText: 'Buy milk and bread.',
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(id: 1, sourceNoteId: note.id, title: 'Buy milk'),
      _testSuggestion(id: 2, sourceNoteId: note.id, title: 'Buy bread'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    final confirmButton = find.widgetWithText(
      FilledButton,
      'Add selected',
    );
    final confirmDismissButton = find.widgetWithText(
      OutlinedButton,
      'Add and clear rest',
    );
    expect(
      tester.widget<FilledButton>(confirmButton).onPressed,
      isNull,
    );
    expect(
      tester.widget<OutlinedButton>(confirmDismissButton).onPressed,
      isNull,
    );

    expect(find.text('Select all'), findsNothing);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('review-select-all-checkbox')),
    );
    await pumpTestFrames(tester);

    expect(
      tester.widget<FilledButton>(confirmButton).onPressed,
      isNotNull,
    );
    expect(
      tester.widget<OutlinedButton>(confirmDismissButton).onPressed,
      isNotNull,
    );
    expect(find.byKey(const ValueKey('review-clear-selection-button')),
        findsOneWidget);

    await cleanupWidgetTest(tester);
  });

  testWidgets(
      'AiNoteReviewSheet keeps long content scrollable and uses symmetric bulk actions',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final longParagraph = List<String>.generate(
      24,
      (index) =>
          '${index + 1}. Journal pattern: when the app feels slow I need clear timing, not guessing.',
    ).join('\n\n');
    final note = _testNote(
      id: 23,
      title: 'Large review note',
      originalText: longParagraph,
      refinedText: longParagraph,
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(id: 1, sourceNoteId: note.id, title: 'Buy milk'),
      _testSuggestion(id: 2, sourceNoteId: note.id, title: 'Buy bread'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('review-select-all-checkbox')),
    );
    await pumpTestFrames(tester);

    final deleteRect =
        tester.getRect(find.widgetWithText(OutlinedButton, 'Delete').first);
    final addSelectedRect =
        tester.getRect(find.widgetWithText(FilledButton, 'Add selected'));
    final addClearRect = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Add and clear rest').last);

    expect(
        (deleteRect.center.dy - addSelectedRect.center.dy).abs(), lessThan(12));
    expect(deleteRect.left, lessThan(addSelectedRect.left));
    expect(addClearRect.top, greaterThan(deleteRect.bottom));
    expect(
      (addClearRect.center.dx - (tester.view.physicalSize.width / 2)).abs(),
      lessThan(24),
    );
    expect(tester.takeException(), isNull);

    await cleanupWidgetTest(tester);
  });

  testWidgets('AiNoteReviewSheet marks recovered suggestions clearly',
      (tester) async {
    final note = _testNote(
      id: 3,
      title: 'Recovered action note',
      originalText: 'meeting tomorrow at 10, call Diana',
      refinedText: 'Meeting tomorrow at 10. Call Diana.',
    );
    final recoveredMetadata = AiSuggestionDraft.buildMetadataJson(
      existingMetadataJson: null,
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(
        id: 1,
        sourceNoteId: note.id,
        title: 'Call Diana',
        metadataJson:
            '{"recovered_action_suggestions":true,"action_extract_failure_stage":"timeout"}',
      ),
      _testSuggestion(
        id: 2,
        sourceNoteId: note.id,
        title: 'Meeting tomorrow at 10',
        metadataJson: recoveredMetadata,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AiNoteReviewSheet(note: note),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    expect(find.text('Recovered'), findsOneWidget);

    await cleanupWidgetTest(tester);
  });

  testWidgets('Confirm Selected applies only selected suggestions',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final aiRepository = _RecordingAiRepository(db);
    final executor = _RecordingSuggestionExecutor(db);
    addTearDown(db.close);
    final note = _testNote(
      id: 30,
      title: 'Review note',
      originalText: 'buy milk and bread',
      refinedText: 'Buy milk and bread.',
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(id: 1, sourceNoteId: note.id, title: 'Buy milk'),
      _testSuggestion(id: 2, sourceNoteId: note.id, title: 'Buy bread'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiRepositoryProvider.overrideWithValue(aiRepository),
          aiSuggestionExecutorProvider.overrideWithValue(executor),
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          home: Scaffold(body: AiNoteReviewSheet(note: note)),
        ),
      ),
    );
    await pumpTestFrames(tester);

    await tapVisible(
      tester,
      find.descendant(
        of: find.ancestor(
          of: find.text('Buy milk'),
          matching: find.byType(DecoratedBox),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    await pumpTestFrames(tester);
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Add selected'));
    await pumpTestFrames(tester);

    expect(executor.appliedSuggestionIds, <int>[1]);
    expect(aiRepository.rejectedCalls, isEmpty);

    await cleanupWidgetTest(tester);
  });

  testWidgets(
      'Confirm Selected and Dismiss Rest rejects unselected suggestions',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final aiRepository = _RecordingAiRepository(db);
    final executor = _RecordingSuggestionExecutor(db);
    addTearDown(db.close);
    final note = _testNote(
      id: 31,
      title: 'Review note',
      originalText: 'buy milk and bread',
      refinedText: 'Buy milk and bread.',
    );
    final suggestions = <AiSuggestionEntry>[
      _testSuggestion(id: 1, sourceNoteId: note.id, title: 'Buy milk'),
      _testSuggestion(id: 2, sourceNoteId: note.id, title: 'Buy bread'),
      _testSuggestion(id: 3, sourceNoteId: note.id, title: 'Buy cheese'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiRepositoryProvider.overrideWithValue(aiRepository),
          aiSuggestionExecutorProvider.overrideWithValue(executor),
          noteSuggestionsProvider(
            (noteId: note.id, noteRevision: note.aiRevision),
          ).overrideWith((ref) => Stream.value(suggestions)),
        ],
        child: MaterialApp(
          home: Scaffold(body: AiNoteReviewSheet(note: note)),
        ),
      ),
    );
    await pumpTestFrames(tester);

    await tapVisible(
      tester,
      find.descendant(
        of: find.ancestor(
          of: find.text('Buy bread'),
          matching: find.byType(DecoratedBox),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    await pumpTestFrames(tester);
    await tapVisible(
      tester,
      find.widgetWithText(OutlinedButton, 'Add and clear rest'),
    );
    await pumpTestFrames(tester);

    expect(executor.appliedSuggestionIds, <int>[2]);
    expect(aiRepository.trashedCalls, hasLength(1));
    expect(aiRepository.trashedCalls.single, <int>[1, 3]);

    await cleanupWidgetTest(tester);
  });
}

Note _testNote({
  required int id,
  required String title,
  required String originalText,
  required String refinedText,
  String aiStatus = AiNoteStatus.succeeded,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return Note(
    id: id,
    title: title,
    originalText: originalText,
    refinedText: refinedText,
    aiStatus: aiStatus,
    aiRevision: 1,
    createdAt: now,
    updatedAt: now,
    manualOrder: id,
    isPinned: false,
    isArchived: false,
    isChecklist: false,
  );
}

AiSuggestionEntry _testSuggestion({
  required int id,
  required int sourceNoteId,
  required String title,
  String kind = 'task',
  String? category,
  String? details,
  String? metadataJson,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return AiSuggestionEntry(
    id: id,
    sourceNoteId: sourceNoteId,
    noteRevision: 1,
    kind: kind,
    status: 'pending',
    title: title,
    category: category,
    details: details,
    metadataJson: metadataJson,
    strength: 'soft',
    surfaceState: 'note_only',
    createdAt: now,
    updatedAt: now,
    trashedAt: null,
    trashedWithSourceNote: false,
  );
}
