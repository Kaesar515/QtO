import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/screens/notes_screen.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/widget_test_harness.dart';

void main() {
  testWidgets('App smoke test loads notes shell', (WidgetTester tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());

    addTearDown(() async {
      await cleanupWidgetTest(tester, dispose: db.close);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          activeNotesProvider.overrideWith(
            (ref) => Stream.value(const <Note>[]),
          ),
          noteAttachmentsProvider.overrideWith(
            (ref, noteId) => Stream.value(const <NoteAttachment>[]),
          ),
          pendingSuggestionCountProvider.overrideWith(
            (ref, noteId) => Stream.value(0),
          ),
          labelColorDefaultsProvider.overrideWith(
            (ref) => Stream.value(const <String, int>{}),
          ),
          pinnedLabelsProvider.overrideWith(
            (ref) => Stream.value(const <String>[]),
          ),
          noteBackendLabelProvider.overrideWith(
            (ref) => 'CPU (llama.cpp)',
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

    expect(find.text('Search MindFlow'), findsOneWidget);
    expect(find.text('No notes yet'), findsOneWidget);
  });
}
