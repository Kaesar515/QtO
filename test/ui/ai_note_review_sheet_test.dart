import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';
import 'package:drift/native.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';

import '../helpers/widget_test_harness.dart';

class _RecordingAiRepository extends AiRepository {
  _RecordingAiRepository(AppDatabase db) : super(db);

  final List<List<int>> rejectedCalls = <List<int>>[];

  @override
  Future<void> rejectSuggestions(Iterable<int> suggestionIds) async {
    rejectedCalls.add(List<int>.from(suggestionIds));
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
    expect(find.text('Show original'), findsOneWidget);

    await tester.tap(find.text('Show original'));
    await pumpTestFrames(tester);

    expect(find.text('Original note'), findsOneWidget);
    expect(find.text('meet prof maybe tuesday'), findsOneWidget);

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
      ElevatedButton,
      'Confirm Selected',
    );
    final confirmDismissButton = find.widgetWithText(
      ElevatedButton,
      'Confirm Selected and Dismiss Rest',
    );
    expect(
      tester.widget<ElevatedButton>(confirmButton).onPressed,
      isNull,
    );
    expect(
      tester.widget<ElevatedButton>(confirmDismissButton).onPressed,
      isNull,
    );

    await tapVisible(tester, find.text('Select all'));
    await pumpTestFrames(tester);

    expect(
      tester.widget<ElevatedButton>(confirmButton).onPressed,
      isNotNull,
    );
    expect(
      tester.widget<ElevatedButton>(confirmDismissButton).onPressed,
      isNotNull,
    );
    expect(find.text('Clear selection'), findsOneWidget);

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

    await tapVisible(tester, find.byType(Checkbox).first);
    await pumpTestFrames(tester);
    await tapVisible(
        tester, find.widgetWithText(ElevatedButton, 'Confirm Selected'));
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
      find.widgetWithText(ElevatedButton, 'Confirm Selected and Dismiss Rest'),
    );
    await pumpTestFrames(tester);

    expect(executor.appliedSuggestionIds, <int>[2]);
    expect(aiRepository.rejectedCalls, hasLength(1));
    expect(aiRepository.rejectedCalls.single, <int>[1, 3]);

    await cleanupWidgetTest(tester);
  });
}

Note _testNote({
  required int id,
  required String title,
  required String originalText,
  required String refinedText,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return Note(
    id: id,
    title: title,
    originalText: originalText,
    refinedText: refinedText,
    aiStatus: AiNoteStatus.succeeded,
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
  String? details,
  String? metadataJson,
}) {
  final now = DateTime(2026, 4, 15, 12);
  return AiSuggestionEntry(
    id: id,
    sourceNoteId: sourceNoteId,
    noteRevision: 1,
    kind: 'task',
    status: 'pending',
    title: title,
    details: details,
    metadataJson: metadataJson,
    strength: 'soft',
    surfaceState: 'note_only',
    createdAt: now,
    updatedAt: now,
  );
}
