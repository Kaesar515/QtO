import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/note_list_query.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ui/screens/notes_screen.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/widget_test_harness.dart';

void main() {
  testWidgets('App smoke test loads notes shell', (WidgetTester tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          visibleNoteRowsProvider.overrideWith(
            (ref, query) => Stream.value(const <VisibleNoteRow>[]),
          ),
          noteCardNoteStreamProvider.overrideWith(
            (ref, noteId) => Stream.value(null),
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
          aiRuntimeSelectionProvider.overrideWith(
            (ref) => Stream.value(null),
          ),
          aiNoteRoutePolicyProvider.overrideWith(
            (ref) => Stream.value(null),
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
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: NotesScreen(),
          ),
        ),
      ),
    );
    await pumpTestFrames(tester);

    expect(find.text('Search QtO'), findsOneWidget);
    expect(find.text('No notes yet'), findsOneWidget);

    await cleanupWidgetTest(
      tester,
      dispose: () async {
        await db.close();
      },
    );
  });
}
