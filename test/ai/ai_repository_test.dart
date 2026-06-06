import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/domain/entities/ai_job_status.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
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

    test('ai_suggestions table exposes trash metadata columns', () async {
      final rows = await db.customSelect(
        "PRAGMA table_info(ai_suggestions)",
      ).get();
      final names = rows.map((row) => row.read<String>('name')).toSet();
      expect(names, contains('trashed_at'));
      expect(names, contains('trashed_with_source_note'));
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

    test('watchPendingSuggestions excludes directly trashed suggestions',
        () async {
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'meeting tomorrow at 10',
            ),
          );
      final now = DateTime.now();

      final visibleId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Visible task',
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      final trashedId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Hidden task',
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await repository.trashSuggestions([trashedId], now: now);

      final visible = await repository.watchPendingSuggestions().first;

      expect(visible.map((item) => item.id), contains(visibleId));
      expect(visible.map((item) => item.id), isNot(contains(trashedId)));
    });

    test('directly trashed suggestions can be watched and restored', () async {
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'meeting tomorrow at 10',
            ),
          );
      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Hidden task',
            ),
          );

      await repository.trashSuggestions([suggestionId]);
      var trashed = await repository.watchDirectlyTrashedSuggestions().first;
      expect(trashed.map((item) => item.id), contains(suggestionId));

      await repository.restoreTrashedSuggestion(suggestionId);
      trashed = await repository.watchDirectlyTrashedSuggestions().first;
      expect(trashed.map((item) => item.id), isNot(contains(suggestionId)));
    });

    test('permanentlyDeleteSuggestion removes trashed suggestion', () async {
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'meeting tomorrow at 10',
            ),
          );
      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Delete me',
            ),
          );
      await repository.trashSuggestions([suggestionId]);

      final removed = await repository.permanentlyDeleteSuggestion(suggestionId);
      final row = await (db.select(db.aiSuggestions)
            ..where((t) => t.id.equals(suggestionId)))
          .getSingleOrNull();

      expect(removed, 1);
      expect(row, isNull);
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

    test('persistSuccess stores multiple deduped suggestions', () async {
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'buy milk and call Diana tomorrow',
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
        resolvedTitle: 'Buy milk and call Diana tomorrow',
        result: AiProcessResult.success(
          refinedText: 'Buy milk and call Diana tomorrow.',
          suggestions: const <AiSuggestionDraft>[
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy milk',
              category: AiCategory.task,
              suggestedDestination: 'today',
              extractedText: 'buy milk',
            ),
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Call Diana tomorrow',
              category: AiCategory.task,
              suggestedDestination: 'week',
              extractedText: 'call Diana tomorrow',
            ),
          ],
        ),
      );

      final suggestions = await (db.select(db.aiSuggestions)
            ..where((t) => t.sourceNoteId.equals(noteId))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();

      expect(applied, isTrue);
      expect(suggestions, hasLength(2));
      expect(
        suggestions.map((item) => item.title),
        <String>['Buy milk', 'Call Diana tomorrow'],
      );
    });

    test('queueExistingNote preserves existing refined text and updatedAt',
        () async {
      final originalUpdatedAt = DateTime.utc(2026, 5, 10, 18, 0);
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'original text',
              refinedText: const Value('Existing refined text'),
              updatedAt: Value(originalUpdatedAt),
            ),
          );

      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );

      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();

      expect(queued, isNotNull);
      expect(note.refinedText, 'Existing refined text');
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.queued);
    });

    test('status-only AI note transitions keep updatedAt stable', () async {
      final originalUpdatedAt = DateTime.utc(2026, 5, 10, 18, 10);
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'original text',
              updatedAt: Value(originalUpdatedAt),
            ),
          );

      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );
      expect(queued, isNotNull);

      await repository.markJobProcessing(
        jobId: queued!.jobId,
        noteId: noteId,
        noteRevision: queued.note.aiRevision,
      );
      var note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.processing);

      await repository.markNoteRetrying(
        noteId: noteId,
        expectedRevision: queued.note.aiRevision,
        message: 'Retrying now',
      );
      note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.retrying);

      final queuedForThermalPause = await repository.markJobQueuedForThermalPause(
        jobId: queued.jobId,
        noteId: noteId,
        expectedRevision: queued.note.aiRevision,
        message: 'Cooling down',
      );
      expect(queuedForThermalPause, isTrue);
      note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.queued);

      final dismissed = await repository.dismissNoteActivity(
        noteId: noteId,
        expectedRevision: queued.note.aiRevision,
      );
      expect(dismissed, isTrue);
      note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.dismissed);
    });

    test('persistFailure keeps updatedAt stable while recording failure state',
        () async {
      final originalUpdatedAt = DateTime.utc(2026, 5, 10, 18, 20);
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'original text',
              updatedAt: Value(originalUpdatedAt),
            ),
          );

      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );

      final persisted = await repository.persistFailure(
        jobId: queued!.jobId,
        noteId: noteId,
        expectedRevision: queued.note.aiRevision,
        stage: 'scheduler_exception',
        error: 'Something failed',
      );

      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();
      final job = await repository.getJobForNoteRevision(
        noteId: noteId,
        noteRevision: queued.note.aiRevision,
      );

      expect(persisted, isTrue);
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.failed);
      expect(note.lastAiProcessedAt, isNotNull);
      expect(job, isNotNull);
      expect(job!.status, AiJobStatus.failed.value);
    });

    test(
        'persistIntermediateRefinement skips note row churn when only hidden AI bookkeeping changes',
        () async {
      final originalUpdatedAt = DateTime.utc(2026, 5, 12, 10, 0);
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'original text',
              refinedText: const Value('Refined text'),
              updatedAt: Value(originalUpdatedAt),
            ),
          );
      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );

      final persisted = await repository.persistIntermediateRefinement(
        noteId: noteId,
        expectedRevision: queued!.note.aiRevision,
        resolvedTitle: 'Test',
        result: AiProcessResult.success(
          refinedText: 'Refined text',
          decisionReason: 'hidden intermediate reason',
        ),
      );

      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();

      expect(persisted, isTrue);
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiDecisionReason, equals(null));
    });

    test(
        'persistSuccess keeps updatedAt stable when only AI bookkeeping and status change',
        () async {
      final originalUpdatedAt = DateTime.utc(2026, 5, 12, 10, 15);
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Stable title',
              originalText: 'original text',
              refinedText: const Value('Refined text'),
              updatedAt: Value(originalUpdatedAt),
            ),
          );
      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );

      final persisted = await repository.persistSuccess(
        jobId: queued!.jobId,
        noteId: noteId,
        expectedRevision: queued.note.aiRevision,
        resolvedTitle: 'Stable title',
        result: AiProcessResult.success(
          refinedText: 'Refined text',
          decisionReason: 'final hidden reason',
          commandIntent: AiCommandIntent.none,
        ),
      );

      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();

      expect(persisted, isTrue);
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.succeeded);
      expect(note.lastAiProcessedAt, isNotNull);
      expect(note.aiDecisionReason, 'final hidden reason');
    });

    test('recoverInterruptedNoteJobs keeps updatedAt stable', () async {
      final originalUpdatedAt = DateTime.utc(2026, 5, 10, 18, 30);
      final noteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Test',
              originalText: 'original text',
              updatedAt: Value(originalUpdatedAt),
            ),
          );

      final queued = await repository.queueExistingNote(
        noteId: noteId,
        modelName: 'test-model',
        promptVersion: 'test-prompt',
      );
      await repository.markJobProcessing(
        jobId: queued!.jobId,
        noteId: noteId,
        noteRevision: queued.note.aiRevision,
      );

      final recoveredIds =
          await repository.recoverInterruptedNoteJobs(reason: 'test_recovery');
      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingle();

      expect(recoveredIds, contains(noteId));
      expect(note.updatedAt.isAtSameMomentAs(originalUpdatedAt), isTrue);
      expect(note.aiStatus, AiNoteStatus.retrying);
      expect(note.aiError, 'AI was interrupted and will retry.');
    });

    test('watchPendingSuggestionCount tracks only non-trashed pending suggestions',
        () async {
      final keptNoteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Kept',
              originalText: 'alive',
            ),
          );
      final trashedNoteId = await db.into(db.notes).insert(
            NotesCompanion.insert(
              title: 'Trashed',
              originalText: 'gone',
              trashedAt: Value(DateTime.utc(2026, 5, 11, 12)),
            ),
          );

      await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: keptNoteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Keep me',
            ),
          );
      await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: trashedNoteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Ignore me',
            ),
          );

      final count = await repository.watchPendingSuggestionCount().first;
      expect(count, 1);
    });
  });
}
