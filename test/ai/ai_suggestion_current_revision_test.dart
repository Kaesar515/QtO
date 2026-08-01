import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';

void main() {
  test('pending suggestion streams and counts expose only current revisions',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = AiRepository(db);
    final noteId = await db.into(db.notes).insert(
          NotesCompanion.insert(
            title: 'Current note',
            originalText: 'Private note',
            aiRevision: const Value(2),
          ),
        );
    final staleId = await db.into(db.aiSuggestions).insert(
          AiSuggestionsCompanion.insert(
            sourceNoteId: noteId,
            noteRevision: 1,
            kind: 'task',
            title: 'Stale task',
          ),
        );
    final currentId = await db.into(db.aiSuggestions).insert(
          AiSuggestionsCompanion.insert(
            sourceNoteId: noteId,
            noteRevision: 2,
            kind: 'task',
            title: 'Current task',
          ),
        );

    final allPending = await repository.watchPendingSuggestions().first;
    final notePending =
        await repository.watchSuggestionsForNoteRevision(noteId, 2).first;
    final countsByNote =
        await repository.watchPendingSuggestionCountsByNote().first;
    final noteCount =
        await repository.watchPendingSuggestionCountForNote(noteId).first;
    final totalCount = await repository.watchPendingSuggestionCount().first;

    expect(allPending.map((item) => item.id), <int>[currentId]);
    expect(notePending.map((item) => item.id), <int>[currentId]);
    expect(allPending.map((item) => item.id), isNot(contains(staleId)));
    expect(countsByNote, <int, int>{noteId: 1});
    expect(noteCount, 1);
    expect(totalCount, 1);
  });
}
