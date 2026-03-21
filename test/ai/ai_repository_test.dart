import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';

void main() {
  group('AiRepository', () {
    late AppDatabase db;
    late AiRepository repository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = AiRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('watchPendingSuggestions excludes fresh note-only soft suggestions', () async {
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'meeting tomorrow at 10',
            ),
          );
      final now = DateTime.now();

      await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Explicit task',
              strength: const Value('explicit'),
              surfaceState: const Value('inbox'),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'event',
              title: 'Fresh soft event',
              strength: const Value('soft'),
              surfaceState: const Value('note_only'),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'event',
              title: 'Old soft event',
              strength: const Value('soft'),
              surfaceState: const Value('note_only'),
              createdAt: Value(now.subtract(const Duration(hours: 7))),
              updatedAt: Value(now),
            ),
          );

      final visible = await repository.watchPendingSuggestions().first;

      expect(visible.map((item) => item.title), contains('Explicit task'));
      expect(visible.map((item) => item.title), contains('Old soft event'));
      expect(visible.map((item) => item.title), isNot(contains('Fresh soft event')));
    });
  });
}
