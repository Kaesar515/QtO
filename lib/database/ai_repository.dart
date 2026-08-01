import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/domain/entities/ai_job_status.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return AiRepository(db);
});

typedef DismissNoteActivity = Future<bool> Function({
  required int noteId,
  required int expectedRevision,
});

final dismissNoteActivityProvider = Provider<DismissNoteActivity>((ref) {
  final repository = ref.watch(aiRepositoryProvider);
  return repository.dismissNoteActivity;
});

typedef DisabledAiNoteCleanupResult = ({
  int noteCount,
  int jobCount,
});

class QueuedAiNote {
  final Note note;
  final int jobId;
  final String modelName;

  const QueuedAiNote({
    required this.note,
    required this.jobId,
    required this.modelName,
  });
}

class AiSuggestionApplyEffect<T> {
  final String appliedEntityType;
  final int? appliedEntityId;
  final String? externalRef;
  final T value;

  const AiSuggestionApplyEffect({
    required this.appliedEntityType,
    required this.value,
    this.appliedEntityId,
    this.externalRef,
  });
}

class AiRepository {
  static const softSuggestionPromotionDelay = Duration(hours: 6);
  static const List<String> _pendingNoteStatuses = <String>[
    AiNoteStatus.queued,
    AiNoteStatus.processing,
    AiNoteStatus.retrying,
  ];
  static final List<String> _unfinishedJobStatuses = <String>[
    AiJobStatus.queued.value,
    AiJobStatus.processing.value,
  ];

  final AppDatabase db;

  AiRepository(this.db);

  Stream<List<AiSuggestionEntry>> watchPendingSuggestions({
    Duration softPromotionDelay = const Duration(hours: 6),
  }) {
    final query = db.select(db.aiSuggestions).join([
      innerJoin(
        db.notes,
        db.notes.id.equalsExp(db.aiSuggestions.sourceNoteId),
      ),
    ])
      ..where(
        db.aiSuggestions.status.equals(AiSuggestionStatus.pending.value) &
            db.aiSuggestions.trashedAt.isNull() &
            db.notes.trashedAt.isNull() &
            db.notes.aiRevision.equalsExp(db.aiSuggestions.noteRevision),
      )
      ..orderBy([
        OrderingTerm.desc(db.aiSuggestions.noteRevision),
        OrderingTerm.desc(db.aiSuggestions.createdAt),
      ]);

    return query.watch().map(
          (rows) => rows
              .map((row) => row.readTable(db.aiSuggestions))
              .toList(growable: false),
        );
  }

  Stream<List<AiSuggestionEntry>> watchSuggestionsForNoteRevision(
    int noteId,
    int noteRevision,
  ) {
    final query = db.select(db.aiSuggestions).join([
      innerJoin(
        db.notes,
        db.notes.id.equalsExp(db.aiSuggestions.sourceNoteId),
      ),
    ])
      ..where(
        db.aiSuggestions.sourceNoteId.equals(noteId) &
            db.aiSuggestions.noteRevision.equals(noteRevision) &
            db.aiSuggestions.status.equals(AiSuggestionStatus.pending.value) &
            db.aiSuggestions.trashedAt.isNull() &
            db.notes.trashedAt.isNull() &
            db.notes.aiRevision.equalsExp(db.aiSuggestions.noteRevision),
      )
      ..orderBy([
        OrderingTerm.asc(db.aiSuggestions.id),
      ]);
    return query.watch().map(
          (rows) => rows
              .map((row) => row.readTable(db.aiSuggestions))
              .toList(growable: false),
        );
  }

  Stream<Map<int, int>> watchPendingSuggestionCountsByNote() {
    final countExpr = db.aiSuggestions.id.count();
    final query = db.selectOnly(db.aiSuggestions).join([
      innerJoin(
        db.notes,
        db.notes.id.equalsExp(db.aiSuggestions.sourceNoteId),
      ),
    ])
      ..addColumns([db.aiSuggestions.sourceNoteId, countExpr])
      ..where(
        db.aiSuggestions.status.equals(AiSuggestionStatus.pending.value) &
            db.aiSuggestions.trashedAt.isNull() &
            db.notes.trashedAt.isNull() &
            db.notes.aiRevision.equalsExp(db.aiSuggestions.noteRevision),
      )
      ..groupBy([db.aiSuggestions.sourceNoteId]);

    return query.watch().map((rows) {
      return {
        for (final row in rows)
          row.read(db.aiSuggestions.sourceNoteId)!: row.read(countExpr) ?? 0,
      };
    });
  }

  Stream<int> watchPendingSuggestionCountForNote(int noteId) {
    final countExpr = db.aiSuggestions.id.count();
    final query = db.selectOnly(db.aiSuggestions).join([
      innerJoin(
        db.notes,
        db.notes.id.equalsExp(db.aiSuggestions.sourceNoteId),
      ),
    ])
      ..addColumns([countExpr])
      ..where(
        db.aiSuggestions.sourceNoteId.equals(noteId) &
            db.aiSuggestions.status.equals(AiSuggestionStatus.pending.value) &
            db.aiSuggestions.trashedAt.isNull() &
            db.notes.trashedAt.isNull() &
            db.notes.aiRevision.equalsExp(db.aiSuggestions.noteRevision),
      );

    return query.watchSingle().map((row) => row.read(countExpr) ?? 0);
  }

  Stream<int> watchPendingSuggestionCount() {
    final countExpr = db.aiSuggestions.id.count();
    final query = db.selectOnly(db.aiSuggestions).join([
      innerJoin(
        db.notes,
        db.notes.id.equalsExp(db.aiSuggestions.sourceNoteId),
      ),
    ])
      ..addColumns([countExpr])
      ..where(
        db.aiSuggestions.status.equals(AiSuggestionStatus.pending.value) &
            db.aiSuggestions.trashedAt.isNull() &
            db.notes.trashedAt.isNull() &
            db.notes.aiRevision.equalsExp(db.aiSuggestions.noteRevision),
      );

    return query
        .watchSingle()
        .map((row) => row.read(countExpr) ?? 0)
        .distinct();
  }

  Future<QueuedAiNote?> queueExistingNote({
    required int noteId,
    required String modelName,
    required String promptVersion,
  }) async {
    return db.transaction(() async {
      final note = await (db.select(db.notes)
            ..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null) return null;

      final nextRevision = note.aiRevision + 1;
      final queuedNote = note.copyWith(
        aiStatus: AiNoteStatus.queued,
        aiError: const Value(null),
        aiRevision: nextRevision,
      );
      await db.update(db.notes).replace(queuedNote);

      final jobId = await db.into(db.aiJobs).insert(
            AiJobsCompanion.insert(
              noteId: noteId,
              noteRevision: nextRevision,
              status: Value(AiJobStatus.queued.value),
              modelName: Value(modelName),
              promptVersion: Value(promptVersion),
            ),
          );

      return QueuedAiNote(
        note: queuedNote,
        jobId: jobId,
        modelName: modelName,
      );
    });
  }

  Future<bool> markJobProcessing({
    required int jobId,
    required int noteId,
    required int noteRevision,
  }) async {
    final now = DateTime.now();
    return db.transaction(() async {
      final job = await getJobById(jobId);
      if (job == null ||
          job.noteId != noteId ||
          job.noteRevision != noteRevision ||
          !_unfinishedJobStatuses.contains(job.status) ||
          job.status != AiJobStatus.queued.value) {
        return false;
      }

      final note = await (db.select(db.notes)
            ..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null ||
          note.trashedAt != null ||
          note.aiRevision != noteRevision ||
          !_pendingNoteStatuses.contains(note.aiStatus)) {
        return false;
      }

      final updatedJobs = await (db.update(db.aiJobs)
            ..where(
              (t) =>
                  t.id.equals(jobId) &
                  t.noteId.equals(noteId) &
                  t.noteRevision.equals(noteRevision) &
                  t.status.equals(AiJobStatus.queued.value),
            ))
          .write(
        AiJobsCompanion(
          status: Value(AiJobStatus.processing.value),
          startedAt: Value(now),
        ),
      );

      final updatedNotes = await (db.update(db.notes)
            ..where(
              (t) =>
                  t.id.equals(noteId) &
                  t.aiRevision.equals(noteRevision) &
                  t.aiStatus.isIn(_pendingNoteStatuses),
            ))
          .write(
        const NotesCompanion(
          aiStatus: Value(AiNoteStatus.processing),
          aiError: Value(null),
        ),
      );

      return updatedJobs > 0 && updatedNotes > 0;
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
      ),
    );
  }

  Future<bool> markJobQueuedForThermalPause({
    required int jobId,
    required int noteId,
    required int expectedRevision,
    required String message,
  }) async {
    return db.transaction(() async {
      final note = await (db.select(db.notes)
            ..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();

      if (note == null || note.trashedAt != null) {
        await _discardJob(jobId, 'thermal_pause_missing_or_trashed_note');
        return false;
      }
      if (note.aiRevision != expectedRevision) {
        await _discardJob(jobId, 'thermal_pause_stale_revision');
        return false;
      }

      await (db.update(db.notes)
            ..where(
              (t) =>
                  t.id.equals(noteId) & t.aiRevision.equals(expectedRevision),
            ))
          .write(
        NotesCompanion(
          aiStatus: const Value(AiNoteStatus.queued),
          aiError: Value(message),
        ),
      );

      await (db.update(db.aiJobs)..where((t) => t.id.equals(jobId))).write(
        AiJobsCompanion(
          status: Value(AiJobStatus.queued.value),
          errorStage: const Value('thermal_pause'),
          errorMessage: Value(message),
          finishedAt: const Value(null),
        ),
      );

      return true;
    });
  }

  Future<bool> persistSuccess({
    required int jobId,
    required int noteId,
    required int expectedRevision,
    required String resolvedTitle,
    required AiProcessResult result,
  }) async {
    return db.transaction(() async {
      final job = await getJobById(jobId);
      if (job == null ||
          job.noteId != noteId ||
          job.noteRevision != expectedRevision ||
          !_unfinishedJobStatuses.contains(job.status)) {
        return false;
      }

      final note = await (db.select(db.notes)
            ..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null) {
        await _discardJob(jobId, 'missing_note');
        return false;
      }
      if (note.trashedAt != null) {
        await _discardJob(jobId, 'trashed_note');
        return false;
      }
      if (note.aiRevision != expectedRevision) {
        await _discardJob(jobId, 'stale_revision');
        return false;
      }

      final now = DateTime.now();
      final nextColorIndex = note.colorIndex ?? result.suggestedColorIndex;
      final nextDecisionReason = result.decisionReason?.trim().isEmpty == true
          ? null
          : result.decisionReason;
      final hasCardVisibleChange = _noteCardVisibleFieldsChanged(
        note,
        resolvedTitle: resolvedTitle,
        refinedText: result.refinedText,
        colorIndex: nextColorIndex,
      );
      await (db.delete(db.aiSuggestions)
            ..where(
              (t) =>
                  t.sourceNoteId.equals(noteId) &
                  t.noteRevision.equals(expectedRevision),
            ))
          .go();
      await (db.update(db.aiSuggestions)
            ..where(
              (t) =>
                  t.sourceNoteId.equals(noteId) &
                  t.noteRevision.isNotValue(expectedRevision) &
                  t.status.equals(AiSuggestionStatus.pending.value),
            ))
          .write(
        AiSuggestionsCompanion(
          status: Value(AiSuggestionStatus.superseded.value),
          updatedAt: Value(now),
        ),
      );

      final dedupedSuggestions = _dedupeSuggestionDrafts(result.suggestions);
      if (dedupedSuggestions.isNotEmpty) {
        await db.batch((batch) {
          for (final suggestion in dedupedSuggestions) {
            batch.insert(
              db.aiSuggestions,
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
                metadataJson: Value(suggestion.encodeMetadataJson()),
                strength: Value(suggestion.strength.value),
                surfaceState: Value(suggestion.surfaceState.value),
              ),
            );
          }
        });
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
              aiDecisionReason: Value(nextDecisionReason),
              colorIndex: Value(nextColorIndex),
              lastAiProcessedAt: Value(now),
              updatedAt: hasCardVisibleChange ? now : note.updatedAt,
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

  Future<bool> persistIntermediateRefinement({
    required int jobId,
    required int noteId,
    required int expectedRevision,
    required String resolvedTitle,
    required AiProcessResult result,
  }) async {
    return db.transaction(() async {
      final job = await getJobById(jobId);
      if (job == null ||
          job.noteId != noteId ||
          job.noteRevision != expectedRevision ||
          !_unfinishedJobStatuses.contains(job.status)) {
        return false;
      }

      final note = await (db.select(db.notes)
            ..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null ||
          note.trashedAt != null ||
          note.aiRevision != expectedRevision) {
        return false;
      }

      final nextColorIndex = note.colorIndex ?? result.suggestedColorIndex;
      if (!_noteCardVisibleFieldsChanged(
        note,
        resolvedTitle: resolvedTitle,
        refinedText: result.refinedText,
        colorIndex: nextColorIndex,
      )) {
        return true;
      }

      final now = DateTime.now();
      await db.update(db.notes).replace(
            note.copyWith(
              title: resolvedTitle,
              refinedText: Value(result.refinedText),
              aiPrimaryKind: Value(result.primaryKind?.value),
              aiPrimaryCategory: Value(result.primaryCategory?.value),
              aiConfidence: Value(result.confidence),
              aiIntentClass: Value(result.noteIntentClass?.value),
              aiDecisionReason: Value(
                result.decisionReason?.trim().isEmpty == true
                    ? null
                    : result.decisionReason,
              ),
              colorIndex: Value(nextColorIndex),
              updatedAt: now,
            ),
          );
      return true;
    });
  }

  List<AiSuggestionDraft> _dedupeSuggestionDrafts(
    List<AiSuggestionDraft> suggestions,
  ) {
    if (suggestions.length < 2) {
      return suggestions;
    }

    final deduped = <String, AiSuggestionDraft>{};
    for (final suggestion in suggestions) {
      final key = _suggestionDraftKey(suggestion);
      final existing = deduped[key];
      deduped[key] = existing == null
          ? suggestion
          : _mergeSuggestionDrafts(existing, suggestion);
    }
    return deduped.values.toList(growable: false);
  }

  String _suggestionDraftKey(AiSuggestionDraft suggestion) {
    return [
      suggestion.kind.value,
      _normalizeSuggestionSemanticText(suggestion),
      suggestion.category?.value ?? '',
      suggestion.suggestedDestination ?? '',
      suggestion.dueAt?.toIso8601String() ?? '',
      suggestion.startAt?.toIso8601String() ?? '',
      suggestion.endAt?.toIso8601String() ?? '',
      suggestion.repeatPattern ?? '',
      suggestion.repeatDays.join(','),
      suggestion.isAllDay ? 'all_day' : '',
    ].join('::');
  }

  String _normalizeSuggestionSemanticText(AiSuggestionDraft suggestion) {
    final normalizedTitle = _normalizeSuggestionText(suggestion.title);
    if (normalizedTitle.isNotEmpty) {
      return normalizedTitle;
    }
    return _normalizeSuggestionText(suggestion.extractedText ?? '');
  }

  AiSuggestionDraft _mergeSuggestionDrafts(
    AiSuggestionDraft left,
    AiSuggestionDraft right,
  ) {
    final keepRight =
        _suggestionDraftScore(right) > _suggestionDraftScore(left);
    final preferred = keepRight ? right : left;
    final fallback = keepRight ? left : right;
    return AiSuggestionDraft(
      kind: preferred.kind,
      title:
          preferred.title.trim().isNotEmpty ? preferred.title : fallback.title,
      details: _pickLongerText(preferred.details, fallback.details),
      category: preferred.category ?? fallback.category,
      commandIntent: preferred.commandIntent.isNone
          ? fallback.commandIntent
          : preferred.commandIntent,
      suggestedDestination:
          preferred.suggestedDestination ?? fallback.suggestedDestination,
      dueAt: preferred.dueAt ?? fallback.dueAt,
      startAt: preferred.startAt ?? fallback.startAt,
      endAt: preferred.endAt ?? fallback.endAt,
      repeatPattern: preferred.repeatPattern ?? fallback.repeatPattern,
      repeatDays: preferred.repeatDays.isNotEmpty
          ? preferred.repeatDays
          : fallback.repeatDays,
      taskPriority: preferred.taskPriority ?? fallback.taskPriority,
      taskBucket: preferred.taskBucket ?? fallback.taskBucket,
      colorIndex: preferred.colorIndex ?? fallback.colorIndex,
      confidence:
          _pickHigherConfidence(preferred.confidence, fallback.confidence),
      extractedText: _pickLongerText(
        preferred.extractedText,
        fallback.extractedText,
      ),
      metadataJson:
          preferred.encodeMetadataJson() ?? fallback.encodeMetadataJson(),
      strength: preferred.strength,
      surfaceState: preferred.surfaceState,
    );
  }

  bool _noteCardVisibleFieldsChanged(
    Note note, {
    required String resolvedTitle,
    required String? refinedText,
    required int? colorIndex,
  }) {
    return note.title != resolvedTitle ||
        note.refinedText != refinedText ||
        note.colorIndex != colorIndex;
  }

  int _suggestionDraftScore(AiSuggestionDraft suggestion) {
    return (suggestion.details?.trim().isNotEmpty == true ? 5 : 0) +
        (suggestion.extractedText?.trim().isNotEmpty == true ? 4 : 0) +
        (suggestion.hasSchedule ? 4 : 0) +
        (suggestion.repeatPattern?.trim().isNotEmpty == true ? 3 : 0) +
        (suggestion.repeatDays.isNotEmpty ? 3 : 0) +
        ((suggestion.confidence ?? 0) * 100).round();
  }

  String _normalizeSuggestionText(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r"""[\.,!?:;()\[\]\{\}"']+"""), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String? _pickLongerText(String? left, String? right) {
    final normalizedLeft = left?.trim();
    final normalizedRight = right?.trim();
    if (normalizedLeft == null || normalizedLeft.isEmpty) {
      return normalizedRight;
    }
    if (normalizedRight == null || normalizedRight.isEmpty) {
      return normalizedLeft;
    }
    return normalizedRight.length > normalizedLeft.length
        ? normalizedRight
        : normalizedLeft;
  }

  double? _pickHigherConfidence(double? left, double? right) {
    if (left == null) return right;
    if (right == null) return left;
    return right > left ? right : left;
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
      final job = await getJobById(jobId);
      if (job == null ||
          job.noteId != noteId ||
          job.noteRevision != expectedRevision ||
          !_unfinishedJobStatuses.contains(job.status)) {
        return false;
      }

      final note = await (db.select(db.notes)
            ..where((t) => t.id.equals(noteId)))
          .getSingleOrNull();
      if (note == null) {
        await _discardJob(jobId, 'missing_note');
        return false;
      }
      if (note.trashedAt != null) {
        await _discardJob(jobId, 'trashed_note');
        return false;
      }
      if (note.aiRevision != expectedRevision) {
        await _discardJob(jobId, 'stale_revision');
        return false;
      }

      final now = DateTime.now();
      await db.update(db.notes).replace(
            note.copyWith(
              aiStatus: AiNoteStatus.failed,
              aiError: Value(error),
              lastAiProcessedAt: Value(now),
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

  Future<AiJob?> getJobById(int id) {
    return (db.select(db.aiJobs)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<AiJob?> getJobForNoteRevision({
    required int noteId,
    required int noteRevision,
  }) {
    return (db.select(db.aiJobs)
          ..where(
            (t) =>
                t.noteId.equals(noteId) & t.noteRevision.equals(noteRevision),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.finishedAt)]))
        .getSingleOrNull();
  }

  Future<int> pendingSuggestionCountForNoteRevision({
    required int noteId,
    required int noteRevision,
  }) async {
    final countExpr = db.aiSuggestions.id.count();
    final row = await (db.selectOnly(db.aiSuggestions)
          ..addColumns([countExpr])
          ..where(
            db.aiSuggestions.sourceNoteId.equals(noteId) &
                db.aiSuggestions.noteRevision.equals(noteRevision) &
                db.aiSuggestions.status.equals(
                  AiSuggestionStatus.pending.value,
                ),
          ))
        .getSingle();
    return row.read(countExpr) ?? 0;
  }

  Future<List<AiSuggestionEntry>> getSuggestionsForNoteRevision({
    required int noteId,
    required int noteRevision,
  }) {
    return (db.select(db.aiSuggestions)
          ..where(
            (t) =>
                t.sourceNoteId.equals(noteId) &
                t.noteRevision.equals(noteRevision),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  Future<List<String>> getAttachmentPathsForNote(int noteId) async {
    final attachments = await (db.select(db.noteAttachments)
          ..where((t) => t.noteId.equals(noteId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    return attachments
        .map((item) => item.filePath.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  Future<List<int>> recoverInterruptedNoteJobs({
    String reason = 'interrupted_by_app_resume',
  }) {
    return db.transaction(() async {
      final now = DateTime.now();
      final notes = await (db.select(db.notes)
            ..where(
              (t) =>
                  t.aiStatus.isIn(_pendingNoteStatuses) &
                  t.isArchived.equals(false) &
                  t.trashedAt.isNull(),
            ))
          .get();
      final noteIds = notes.map((note) => note.id).toList(growable: false);
      if (noteIds.isEmpty) {
        return noteIds;
      }

      await (db.update(db.aiJobs)
            ..where(
              (t) =>
                  t.noteId.isIn(noteIds) &
                  t.status.isIn(_unfinishedJobStatuses),
            ))
          .write(
        AiJobsCompanion(
          status: Value(AiJobStatus.discarded.value),
          finishedAt: Value(now),
          errorStage: Value(reason),
          errorMessage: const Value(
            'Previous AI note work was interrupted before completion.',
          ),
        ),
      );

      await (db.update(db.notes)..where((t) => t.id.isIn(noteIds))).write(
        const NotesCompanion(
          aiStatus: Value(AiNoteStatus.retrying),
          aiError: Value('AI was interrupted and will retry.'),
        ),
      );

      return noteIds;
    });
  }

  Future<bool> markJobNotified(int jobId) async {
    final updatedCount =
        await (db.update(db.aiJobs)..where((t) => t.id.equals(jobId))).write(
      AiJobsCompanion(
        notifiedAt: Value(DateTime.now()),
      ),
    );
    return updatedCount > 0;
  }

  Future<List<AiSuggestionEntry>> getSuggestionsByIds(Iterable<int> ids) {
    final values = ids.toList(growable: false);
    if (values.isEmpty) return Future.value(const []);
    return (db.select(db.aiSuggestions)..where((t) => t.id.isIn(values))).get();
  }

  Future<AiSuggestionEntry?> getCurrentPendingSuggestion(int suggestionId) {
    final query = db.select(db.aiSuggestions).join([
      innerJoin(
        db.notes,
        db.notes.id.equalsExp(db.aiSuggestions.sourceNoteId),
      ),
    ])
      ..where(
        db.aiSuggestions.id.equals(suggestionId) &
            db.aiSuggestions.status.equals(AiSuggestionStatus.pending.value) &
            db.aiSuggestions.trashedAt.isNull() &
            db.notes.trashedAt.isNull() &
            db.notes.aiRevision.equalsExp(db.aiSuggestions.noteRevision),
      );
    return query.getSingleOrNull().then(
          (row) => row?.readTable(db.aiSuggestions),
        );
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
    return (db.update(db.aiSuggestions)
          ..where((t) => t.id.equals(suggestionId)))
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

  Future<void> trashSuggestions(
    Iterable<int> ids, {
    DateTime? now,
  }) async {
    final values = ids.toList(growable: false);
    if (values.isEmpty) return;
    final timestamp = now ?? DateTime.now();
    await (db.update(db.aiSuggestions)..where((t) => t.id.isIn(values))).write(
      AiSuggestionsCompanion(
        trashedAt: Value(timestamp),
        trashedWithSourceNote: const Value(false),
        updatedAt: Value(timestamp),
      ),
    );
  }

  Stream<List<AiSuggestionEntry>> watchDirectlyTrashedSuggestions() {
    return (db.select(db.aiSuggestions)
          ..where(
            (t) =>
                t.trashedAt.isNotNull() & t.trashedWithSourceNote.equals(false),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.trashedAt),
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  Future<bool> restoreTrashedSuggestion(int suggestionId) async {
    final updated = await (db.update(db.aiSuggestions)
          ..where((t) => t.id.equals(suggestionId)))
        .write(
      AiSuggestionsCompanion(
        trashedAt: const Value(null),
        trashedWithSourceNote: const Value(false),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return updated > 0;
  }

  Future<int> permanentlyDeleteSuggestion(int suggestionId) {
    return (db.delete(db.aiSuggestions)
          ..where((t) => t.id.equals(suggestionId)))
        .go();
  }

  Future<int> purgeTrashedSuggestionsBefore(DateTime cutoff) {
    return (db.delete(db.aiSuggestions)
          ..where(
            (t) =>
                t.trashedAt.isNotNull() &
                t.trashedAt.isSmallerThanValue(cutoff),
          ))
        .go();
  }

  Future<bool> dismissNoteActivity({
    required int noteId,
    required int expectedRevision,
  }) async {
    final updated = await (db.update(db.notes)
          ..where(
            (t) => t.id.equals(noteId) & t.aiRevision.equals(expectedRevision),
          ))
        .write(
      const NotesCompanion(
        aiStatus: Value(AiNoteStatus.dismissed),
        aiError: Value(null),
      ),
    );
    return updated > 0;
  }

  Future<DisabledAiNoteCleanupResult> dismissPendingNoteWorkForDisabledAi({
    Set<int> forcedNoteIds = const <int>{},
    String reason = 'ai_disabled_by_user',
  }) {
    return db.transaction(() async {
      final pendingNotes = await (db.select(db.notes)
            ..where((t) => t.aiStatus.isIn(_pendingNoteStatuses)))
          .get();
      final noteIds = <int>{
        ...pendingNotes.map((note) => note.id),
        ...forcedNoteIds,
      };
      final notesToDismiss = noteIds.isEmpty
          ? const <Note>[]
          : await (db.select(db.notes)..where((t) => t.id.isIn(noteIds))).get();

      final jobCount = await (db.update(db.aiJobs)
            ..where((t) => t.status.isIn(_unfinishedJobStatuses)))
          .write(
        AiJobsCompanion(
          status: Value(AiJobStatus.discarded.value),
          finishedAt: Value(DateTime.now()),
          errorStage: Value(reason),
        ),
      );

      for (final note in notesToDismiss) {
        await db.update(db.notes).replace(
              note.copyWith(
                aiStatus: AiNoteStatus.dismissed,
                aiError: const Value(null),
                aiRevision: note.aiRevision + 1,
              ),
            );
      }

      return (
        noteCount: notesToDismiss.length,
        jobCount: jobCount,
      );
    });
  }

  Future<DisabledAiNoteCleanupResult> dismissNoteWorkForDisabledAi({
    required int noteId,
    String reason = 'ai_disabled_queue_guard',
  }) {
    return db.transaction(() async {
      final note = await (db.select(db.notes)
            ..where(
              (t) =>
                  t.id.equals(noteId) & t.aiStatus.isIn(_pendingNoteStatuses),
            ))
          .getSingleOrNull();
      if (note == null) {
        return (
          noteCount: 0,
          jobCount: 0,
        );
      }

      final jobCount = await (db.update(db.aiJobs)
            ..where(
              (t) =>
                  t.noteId.equals(noteId) &
                  t.status.isIn(_unfinishedJobStatuses),
            ))
          .write(
        AiJobsCompanion(
          status: Value(AiJobStatus.discarded.value),
          finishedAt: Value(DateTime.now()),
          errorStage: Value(reason),
        ),
      );

      await db.update(db.notes).replace(
            note.copyWith(
              aiStatus: AiNoteStatus.dismissed,
              aiError: const Value(null),
              aiRevision: note.aiRevision + 1,
            ),
          );

      return (
        noteCount: 1,
        jobCount: jobCount,
      );
    });
  }

  Future<void> markSuggestionApplied(
    int suggestionId, {
    required String appliedEntityType,
    int? appliedEntityId,
    String? externalRef,
  }) {
    return (db.update(db.aiSuggestions)
          ..where((t) => t.id.equals(suggestionId)))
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

  /// Durably claims one current suggestion before an external handoff.
  ///
  /// Unlike [applyPendingSuggestionAtomically], this claim is committed before
  /// control leaves SQLite. If the process dies after opening another app, the
  /// persisted `applying` state prevents an automatic duplicate handoff.
  Future<AiSuggestionEntry?> claimPendingSuggestionForExternalHandoff(
    int suggestionId,
  ) {
    return db.transaction(() async {
      final claimed = await db.customUpdate(
        '''
        UPDATE ai_suggestions
        SET status = ?, updated_at = ?
        WHERE id = ?
          AND status = ?
          AND trashed_at IS NULL
          AND EXISTS (
            SELECT 1
            FROM notes
            WHERE notes.id = ai_suggestions.source_note_id
              AND notes.trashed_at IS NULL
              AND notes.ai_revision = ai_suggestions.note_revision
          )
        ''',
        variables: <Variable<Object>>[
          Variable.withString(AiSuggestionStatus.applying.value),
          Variable.withDateTime(DateTime.now()),
          Variable.withInt(suggestionId),
          Variable.withString(AiSuggestionStatus.pending.value),
        ],
        updates: {db.aiSuggestions},
      );
      if (claimed != 1) return null;
      return (db.select(db.aiSuggestions)
            ..where((row) => row.id.equals(suggestionId)))
          .getSingle();
    });
  }

  Future<bool> completeExternalSuggestionHandoff(
    int suggestionId, {
    required String appliedEntityType,
    String? externalRef,
  }) async {
    final updated = await (db.update(db.aiSuggestions)
          ..where(
            (row) =>
                row.id.equals(suggestionId) &
                row.status.equals(AiSuggestionStatus.applying.value),
          ))
        .write(
      AiSuggestionsCompanion(
        status: Value(AiSuggestionStatus.applied.value),
        appliedEntityType: Value(appliedEntityType),
        externalRef: Value(externalRef),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return updated == 1;
  }

  Future<bool> releaseExternalSuggestionHandoffClaim(
    int suggestionId,
  ) async {
    final updated = await (db.update(db.aiSuggestions)
          ..where(
            (row) =>
                row.id.equals(suggestionId) &
                row.status.equals(AiSuggestionStatus.applying.value),
          ))
        .write(
      AiSuggestionsCompanion(
        status: Value(AiSuggestionStatus.pending.value),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return updated == 1;
  }

  Future<bool> failExternalSuggestionHandoffClaim(
    int suggestionId,
  ) async {
    final updated = await (db.update(db.aiSuggestions)
          ..where(
            (row) =>
                row.id.equals(suggestionId) &
                row.status.equals(AiSuggestionStatus.applying.value),
          ))
        .write(
      AiSuggestionsCompanion(
        status: Value(AiSuggestionStatus.failed.value),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return updated == 1;
  }

  /// Claims and applies an internal suggestion in one SQLite transaction.
  /// The callback must only mutate [db]; external side effects cannot roll back.
  Future<AiSuggestionApplyEffect<T>?> applyPendingSuggestionAtomically<T>(
    int suggestionId, {
    required Future<AiSuggestionApplyEffect<T>> Function(
      AiSuggestionEntry suggestion,
    ) applySideEffect,
  }) {
    return db.transaction(() async {
      final claimed = await db.customUpdate(
        '''
        UPDATE ai_suggestions
        SET status = ?, updated_at = ?
        WHERE id = ?
          AND status = ?
          AND trashed_at IS NULL
          AND EXISTS (
            SELECT 1
            FROM notes
            WHERE notes.id = ai_suggestions.source_note_id
              AND notes.trashed_at IS NULL
              AND notes.ai_revision = ai_suggestions.note_revision
          )
        ''',
        variables: <Variable<Object>>[
          Variable.withString(AiSuggestionStatus.applying.value),
          Variable.withDateTime(DateTime.now()),
          Variable.withInt(suggestionId),
          Variable.withString(AiSuggestionStatus.pending.value),
        ],
        updates: {db.aiSuggestions},
      );
      if (claimed != 1) return null;

      final current = await (db.select(db.aiSuggestions)
            ..where((row) => row.id.equals(suggestionId)))
          .getSingle();
      final effect = await applySideEffect(current);
      final completed = await (db.update(db.aiSuggestions)
            ..where(
              (row) =>
                  row.id.equals(suggestionId) &
                  row.status.equals(AiSuggestionStatus.applying.value),
            ))
          .write(
        AiSuggestionsCompanion(
          status: Value(AiSuggestionStatus.applied.value),
          appliedEntityType: Value(effect.appliedEntityType),
          appliedEntityId: Value(effect.appliedEntityId),
          externalRef: Value(effect.externalRef),
          updatedAt: Value(DateTime.now()),
        ),
      );
      if (completed != 1) {
        throw StateError('Suggestion claim was lost before completion.');
      }
      return effect;
    });
  }

  Future<void> markSuggestionFailed(int suggestionId) {
    return (db.update(db.aiSuggestions)
          ..where((t) => t.id.equals(suggestionId)))
        .write(
      AiSuggestionsCompanion(
        status: Value(AiSuggestionStatus.failed.value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> discardQueuedJob(
    int jobId, {
    required String reason,
  }) {
    return _discardJob(jobId, reason);
  }

  Future<void> _discardJob(int jobId, String reason) {
    return (db.update(db.aiJobs)
          ..where(
            (t) => t.id.equals(jobId) & t.status.isIn(_unfinishedJobStatuses),
          ))
        .write(
      AiJobsCompanion(
        status: Value(AiJobStatus.discarded.value),
        finishedAt: Value(DateTime.now()),
        errorStage: Value(reason),
      ),
    );
  }
}
