import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/ui/widgets/ai_note_review_sheet.dart';

import '../helpers/widget_test_harness.dart';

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

  testWidgets('AiNoteReviewSheet collapses extra suggestions behind show more',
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

    expect(find.text('Fourth suggestion'), findsNothing);
    expect(find.text('Show more (1)'), findsOneWidget);

    await tester.tap(find.text('Show more (1)'));
    await pumpTestFrames(tester);

    expect(find.text('Show fewer'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Fourth suggestion'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await pumpTestFrames(tester);

    expect(find.text('Fourth suggestion'), findsOneWidget);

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
    strength: 'soft',
    surfaceState: 'note_only',
    createdAt: now,
    updatedAt: now,
  );
}
