import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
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

    test('watchPendingSuggestions includes fresh note-only suggestions immediately', () async {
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
      expect(visible.map((item) => item.title), contains('Fresh soft event'));
    });

    test('persistSuccess applies AI note color only when note has no manual color',
        () async {
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'study db chapter',
            ),
          );
      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );

      final applied = await repository.persistSuccess(
        jobId: queued!.jobId,
        noteId: noteId,
        expectedRevision: queued.note.aiRevision,
        resolvedTitle: 'Study DB Chapter',
        result: AiProcessResult.success(
          refinedText: 'Study DB chapter',
          suggestedColorIndex: 4,
          commandIntent: AiCommandIntent.none,
        ),
      );

      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();

      expect(applied, isTrue);
      expect(note.colorIndex, 4);
    });

    test('persistSuccess keeps manual note color over AI suggested color', () async {
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'shopping list',
              colorIndex: const Value(2),
            ),
          );
      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );

      final applied = await repository.persistSuccess(
        jobId: queued!.jobId,
        noteId: noteId,
        expectedRevision: queued.note.aiRevision,
        resolvedTitle: 'Shopping List',
        result: AiProcessResult.success(
          refinedText: 'Shopping list',
          suggestedColorIndex: 4,
          commandIntent: AiCommandIntent.none,
        ),
      );

      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();

      expect(applied, isTrue);
      expect(note.colorIndex, 2);
    });
  });
}
