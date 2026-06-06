import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/ui/components/app_search_bar.dart';
import 'package:mind_flow/ui/screens/trash_screen.dart';

void main() {
  testWidgets('Trash screen shows item type sections', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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
        child: const MaterialApp(home: TrashScreen()),
      ),
    );

    await tester.pump();

    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Routines'), findsOneWidget);
    expect(find.text('Suggestions'), findsOneWidget);
    expect(find.textContaining('30 days'), findsOneWidget);
    expect(find.text('Search trash...'), findsOneWidget);
    expect(find.byType(AppSearchBar), findsOneWidget);
  });

  testWidgets('Trash dialog shows item type sections', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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
        child: const MaterialApp(home: Scaffold(body: TrashDialog())),
      ),
    );

    await tester.pump();

    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Routines'), findsOneWidget);
    expect(find.text('Suggestions'), findsOneWidget);
    expect(find.textContaining('30 days'), findsOneWidget);
  });

  testWidgets('note delete forever asks for confirmation', (tester) async {
    final now = DateTime(2026, 6, 4, 12);
    final note = Note(
      id: 1,
      title: 'Old note',
      originalText: 'Keep this until confirmed',
      aiStatus: AiNoteStatus.succeeded,
      aiRevision: 1,
      createdAt: now,
      updatedAt: now,
      manualOrder: 1,
      isPinned: false,
      isArchived: false,
      isChecklist: false,
      trashedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trashedNotesProvider.overrideWith((ref) => Stream.value([note])),
          trashedTasksProvider
              .overrideWith((ref) => Stream.value(const <Task>[])),
          trashedRoutinesProvider.overrideWith(
            (ref) => Stream.value(const <RoutineItem>[]),
          ),
          trashedSuggestionsProvider.overrideWith(
            (ref) => Stream.value(const <AiSuggestionEntry>[]),
          ),
        ],
        child: const MaterialApp(home: TrashScreen()),
      ),
    );

    await tester.pump();
    await tester.tap(find.text('Delete forever').first);
    await tester.pumpAndSettle();

    expect(find.text('Delete forever?'), findsOneWidget);
    expect(
      find.text('This permanently removes the item from this device.'),
      findsOneWidget,
    );
  });
}
