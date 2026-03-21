import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/domain/entities/ai_job_status.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_status.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_surface_state.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return AiRepository(db);
});

class QueuedAiNote {
  final Note note;
  final int jobId;

  const QueuedAiNote({
    required this.note,
    required this.jobId,
  });
}

class AiRepository {
  static const softSuggestionPromotionDelay = Duration(hours: 6);

  final AppDatabase db;

  AiRepository(this.db);

  Stream<List<AiSuggestionEntry>> watchPendingSuggestions({
    Duration softPromotionDelay = const Duration(hours: 6),
  }) {
    final promotionCutoff = DateTime.now().subtract(softPromotionDelay);
    return (db.select(db.aiSuggestions)
          ..where(
            (t) =>
                t.status.equals(AiSuggestionStatus.pending.value) &
                (t.surfaceState.equals(SuggestionSurfaceState.inbox.value) |
                    (t.surfaceState.equals(
                          SuggestionSurfaceState.noteOnly.value,
                        ) &
                        t.createdAt.isSmallerOrEqualValue(promotionCutoff))),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.noteRevision),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Stream<List<AiSuggestionEntry>> watchSuggestionsForNoteRevision(
    int noteId,
    int noteRevision,
  ) {
    return (db.select(db.aiSuggestions)
          ..where(
            (t) =>
                t.sourceNoteId.equals(noteId) &
                t.noteRevision.equals(noteRevision) &
                t.status.equals(AiSuggestionStatus.pending.value),
          )
          ..orderBy([
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  Stream<Map<int, int>> watchPendingSuggestionCountsByNote() {
    final countExpr = db.aiSuggestions.id.count();
    final query = db.selectOnly(db.aiSuggestions)
      ..addColumns([db.aiSuggestions.sourceNoteId, countExpr])
      ..where(db.aiSuggestions.status.equals(AiSuggestionStatus.pending.value))
      ..groupBy([db.aiSuggestions.sourceNoteId]);

    return query.watch().map((rows) {
      return {
        for (final row in rows)
          row.read(db.aiSuggestions.sourceNoteId)!: row.read(countExpr) ?? 0,
      };
    });
  }

  Stream<int> watchPendingSuggestionCount() {
    return watchPendingSuggestions().map((items) => items.length);
  }

  Future<QueuedAiNote?> queueExistingNote({
    required int noteId,
    required String modelName,
    required String promptVersion,
  }) async {
    return db.transaction(() async {
      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null) return null;

      final now = DateTime.now();
      final nextRevision = note.aiRevision + 1;
      final queuedNote = note.copyWith(
        refinedText: const Value(null),
        aiStatus: AiNoteStatus.queued,
        aiError: const Value(null),
        aiRevision: nextRevision,
        aiPrimaryKind: const Value(null),
        aiPrimaryCategory: const Value(null),
        aiConfidence: const Value(null),
        aiIntentClass: const Value(null),
        aiDecisionReason: const Value(null),
        lastAiProcessedAt: const Value(null),
        updatedAt: now,
      );
      await db.update(db.notes).replace(queuedNote);

      await (db.update(db.aiSuggestions)
            ..where(
              (t) =>
                  t.sourceNoteId.equals(noteId) &
                  t.status.equals(AiSuggestionStatus.pending.value),
            ))
          .write(
        AiSuggestionsCompanion(
          status: Value(AiSuggestionStatus.superseded.value),
          updatedAt: Value(now),
        ),
      );

      final jobId = await db.into(db.aiJobs).insert(
            AiJobsCompanion.insert(
              noteId: noteId,
              noteRevision: nextRevision,
              status: Value(AiJobStatus.queued.value),
              modelName: Value(modelName),
              promptVersion: Value(promptVersion),
            ),
          );

      return QueuedAiNote(note: queuedNote, jobId: jobId);
    });
  }

  Future<void> markJobProcessing({
    required int jobId,
    required int noteId,
    required int noteRevision,
  }) async {
    final now = DateTime.now();
    await db.transaction(() async {
      await (db.update(db.aiJobs)..where((t) => t.id.equals(jobId))).write(
        AiJobsCompanion(
          status: Value(AiJobStatus.processing.value),
          startedAt: Value(now),
        ),
      );

      await (db.update(db.notes)
            ..where(
              (t) => t.id.equals(noteId) & t.aiRevision.equals(noteRevision),
            ))
          .write(
        NotesCompanion(
          aiStatus: const Value(AiNoteStatus.processing),
          aiError: const Value(null),
          updatedAt: Value(now),
        ),
      );
    });
  }

  Future<void> markNoteRetrying({
    required int noteId,
    required int expectedRevision,
    required String message,
  }) {
    return (db.update(db.notes)
          ..where(
            (t) => t.id.equals(noteId) & t.aiRevision.equals(expectedRevision),
          ))
        .write(
      NotesCompanion(
        aiStatus: const Value(AiNoteStatus.retrying),
        aiError: Value(message),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<bool> persistSuccess({
    required int jobId,
    required int noteId,
    required int expectedRevision,
    required String resolvedTitle,
    required AiProcessResult result,
  }) async {
    return db.transaction(() async {
      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null) {
        await _discardJob(jobId, 'missing_note');
        return false;
      }
      if (note.aiRevision != expectedRevision) {
        await _discardJob(jobId, 'stale_revision');
        return false;
      }

      final now = DateTime.now();
      await (db.delete(db.aiSuggestions)
            ..where(
              (t) =>
                  t.sourceNoteId.equals(noteId) &
                  t.noteRevision.equals(expectedRevision),
            ))
          .go();

      for (final suggestion in result.suggestions) {
        await db.into(db.aiSuggestions).insert(
              AiSuggestionsCompanion.insert(
                sourceNoteId: noteId,
                noteRevision: expectedRevision,
                kind: suggestion.kind.value,
                title: suggestion.title,
                details: Value(suggestion.details),
                category: Value(suggestion.category?.value),
                commandIntent: Value(suggestion.commandIntent.value),
                suggestedDestination: Value(suggestion.suggestedDestination),
                dueAt: Value(suggestion.dueAt),
                startAt: Value(suggestion.startAt),
                endAt: Value(suggestion.endAt),
                repeatPattern: Value(suggestion.repeatPattern),
                confidence: Value(suggestion.confidence),
                extractedText: Value(suggestion.extractedText),
                metadataJson: Value(suggestion.metadataJson),
                strength: Value(suggestion.strength.value),
                surfaceState: Value(suggestion.surfaceState.value),
              ),
            );
      }

      await db.update(db.notes).replace(
            note.copyWith(
              title: resolvedTitle,
              refinedText: Value(result.refinedText),
              aiStatus: AiNoteStatus.succeeded,
              aiError: const Value(null),
              aiPrimaryKind: Value(result.primaryKind?.value),
              aiPrimaryCategory: Value(result.primaryCategory?.value),
              aiConfidence: Value(result.confidence),
              aiIntentClass: Value(result.noteIntentClass?.value),
              aiDecisionReason: Value(
                result.decisionReason?.trim().isEmpty == true
                    ? null
                    : result.decisionReason,
              ),
              lastAiProcessedAt: Value(now),
              updatedAt: now,
            ),
          );

      await (db.update(db.aiJobs)..where((t) => t.id.equals(jobId))).write(
        AiJobsCompanion(
          status: Value(AiJobStatus.succeeded.value),
          finishedAt: Value(now),
          errorStage: const Value(null),
          errorMessage: const Value(null),
        ),
      );

      return true;
    });
  }

  Future<bool> persistFailure({
    required int jobId,
    required int noteId,
    required int expectedRevision,
    required String stage,
    required String error,
    String? rawError,
  }) async {
    return db.transaction(() async {
      final note = await (db.select(db.notes)..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null) {
        await _discardJob(jobId, 'missing_note');
        return false;
      }
      if (note.aiRevision != expectedRevision) {
        await _discardJob(jobId, 'stale_revision');
        return false;
      }

      final now = DateTime.now();
      await db.update(db.notes).replace(
            note.copyWith(
              refinedText: const Value(null),
              aiStatus: AiNoteStatus.failed,
              aiError: Value(error),
              aiDecisionReason: const Value(null),
              lastAiProcessedAt: Value(now),
              updatedAt: now,
            ),
          );
      await (db.update(db.aiJobs)..where((t) => t.id.equals(jobId))).write(
        AiJobsCompanion(
          status: Value(AiJobStatus.failed.value),
          finishedAt: Value(now),
          errorStage: Value(stage),
          errorMessage: Value(rawError ?? error),
        ),
      );
      return true;
    });
  }

  Future<AiSuggestionEntry?> getSuggestionById(int id) {
    return (db.select(db.aiSuggestions)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<List<AiSuggestionEntry>> getSuggestionsByIds(Iterable<int> ids) {
    final values = ids.toList(growable: false);
    if (values.isEmpty) return Future.value(const []);
    return (db.select(db.aiSuggestions)..where((t) => t.id.isIn(values))).get();
  }

  Future<void> updateSuggestionDraft({
    required int suggestionId,
    required String title,
    String? details,
    String? category,
    String? suggestedDestination,
    DateTime? dueAt,
    DateTime? startAt,
    DateTime? endAt,
    String? repeatPattern,
  }) {
    return (db.update(db.aiSuggestions)..where((t) => t.id.equals(suggestionId)))
        .write(
      AiSuggestionsCompanion(
        title: Value(title),
        details: Value(details),
        category: Value(category),
        suggestedDestination: Value(suggestedDestination),
        dueAt: Value(dueAt),
        startAt: Value(startAt),
        endAt: Value(endAt),
        repeatPattern: Value(repeatPattern),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> rejectSuggestions(Iterable<int> ids) async {
    final values = ids.toList(growable: false);
    if (values.isEmpty) return;
    await (db.update(db.aiSuggestions)..where((t) => t.id.isIn(values))).write(
      AiSuggestionsCompanion(
        status: Value(AiSuggestionStatus.rejected.value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> markSuggestionApplied(
    int suggestionId, {
    required String appliedEntityType,
    int? appliedEntityId,
    String? externalRef,
  }) {
    return (db.update(db.aiSuggestions)..where((t) => t.id.equals(suggestionId)))
        .write(
      AiSuggestionsCompanion(
        status: Value(AiSuggestionStatus.applied.value),
        appliedEntityType: Value(appliedEntityType),
        appliedEntityId: Value(appliedEntityId),
        externalRef: Value(externalRef),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> markSuggestionFailed(int suggestionId) {
    return (db.update(db.aiSuggestions)..where((t) => t.id.equals(suggestionId)))
        .write(
      AiSuggestionsCompanion(
        status: Value(AiSuggestionStatus.failed.value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> _discardJob(int jobId, String reason) {
    return (db.update(db.aiJobs)..where((t) => t.id.equals(jobId))).write(
      AiJobsCompanion(
        status: Value(AiJobStatus.discarded.value),
        finishedAt: Value(DateTime.now()),
        errorStage: Value(reason),
      ),
    );
  }
}
