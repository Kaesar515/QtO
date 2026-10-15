import 'package:mind_flow/domain/calendar_date.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/application/event_handoff_payload_builder.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';

final aiSuggestionExecutorProvider = Provider<AiSuggestionExecutor>((ref) {
  return AiSuggestionExecutor(
    aiRepository: ref.watch(aiRepositoryProvider),
    tasksRepository: ref.watch(tasksRepositoryProvider),
    routinesRepository: ref.watch(routinesRepositoryProvider),
    notesRepository: ref.watch(notesRepositoryProvider),
    calendarHandoffService: ref.watch(calendarHandoffServiceProvider),
  );
});

class SuggestionExecutionResult {
  final bool applied;
  final String message;

  const SuggestionExecutionResult({
    required this.applied,
    required this.message,
  });
}

class AiSuggestionExecutor {
  final AiRepository aiRepository;
  final TasksRepository tasksRepository;
  final RoutinesRepository routinesRepository;
  final NotesRepository notesRepository;
  final CalendarHandoffService calendarHandoffService;

  const AiSuggestionExecutor({
    required this.aiRepository,
    required this.tasksRepository,
    required this.routinesRepository,
    required this.notesRepository,
    required this.calendarHandoffService,
  });

  Future<SuggestionExecutionResult> applySuggestion(
    AiSuggestionEntry suggestion,
  ) async {
    try {
      switch (AiSuggestionKind.fromValue(suggestion.kind)) {
        case AiSuggestionKind.task:
          return await _applyInternalSuggestion<int>(
            suggestion.id,
            expectedKind: AiSuggestionKind.task,
            applySideEffect: (current) async {
              final currentMetadata = AiSuggestionDraft.decodeMetadataJson(
                current.metadataJson,
              );
              final priority = AiSuggestionDraft.parseTaskPriority(
                    currentMetadata['task_priority'],
                  ) ??
                  TaskPriority.important;
              final taskId = await tasksRepository.addTask(
                sourceNoteId: current.sourceNoteId,
                title: current.title,
                details: current.details,
                dueAt: current.dueAt ?? current.startAt,
                category: current.category,
                priority: priority,
                placement: _resolveTaskPlacement(current),
              );
              return AiSuggestionApplyEffect<int>(
                appliedEntityType: 'task',
                appliedEntityId: taskId,
                value: taskId,
              );
            },
            successMessage: (_) => 'Task created.',
          );
        case AiSuggestionKind.routine:
          return await _applyInternalSuggestion<int>(
            suggestion.id,
            expectedKind: AiSuggestionKind.routine,
            applySideEffect: (current) async {
              final currentMetadata = AiSuggestionDraft.decodeMetadataJson(
                current.metadataJson,
              );
              final repeatDaysCsv = encodeRoutineRepeatDaysCsv(
                AiSuggestionDraft.parseRepeatDays(
                  currentMetadata['repeat_days'],
                ),
              );
              final routineId = await routinesRepository.addRoutine(
                sourceNoteId: current.sourceNoteId,
                title: current.title,
                details: current.details,
                repeatPattern: current.repeatPattern ?? 'daily',
                repeatDaysCsv: repeatDaysCsv,
              );
              return AiSuggestionApplyEffect<int>(
                appliedEntityType: 'routine',
                appliedEntityId: routineId,
                value: routineId,
              );
            },
            successMessage: (_) => 'Routine created.',
          );
        case AiSuggestionKind.label:
          return await _applyInternalSuggestion<String>(
            suggestion.id,
            expectedKind: AiSuggestionKind.label,
            applySideEffect: (current) async {
              final label = (current.category ?? current.title).trim();
              await notesRepository.mergeTags(current.sourceNoteId, [label]);
              final currentMetadata = AiSuggestionDraft.decodeMetadataJson(
                current.metadataJson,
              );
              final suggestedColorIndex = AiSuggestionDraft.parseColorIndex(
                currentMetadata['color_index'],
              );
              if (suggestedColorIndex != null) {
                final note =
                    await notesRepository.getNoteById(current.sourceNoteId);
                if (note != null && note.colorIndex == null) {
                  await notesRepository.updateNote(
                    note.copyWith(colorIndex: Value(suggestedColorIndex)),
                  );
                }
              }
              return AiSuggestionApplyEffect<String>(
                appliedEntityType: 'note_label',
                value: label,
              );
            },
            successMessage: (label) => '"$label" label applied.',
          );
        case AiSuggestionKind.event:
          return await _applyEventSuggestion(suggestion.id);
        case null:
          await aiRepository.markSuggestionFailed(suggestion.id);
          return const SuggestionExecutionResult(
            applied: false,
            message: 'Unsupported suggestion kind.',
          );
      }
    } catch (_) {
      return const SuggestionExecutionResult(
        applied: false,
        message: 'Suggestion execution failed. Please try again.',
      );
    }
  }

  Future<SuggestionExecutionResult> _applyEventSuggestion(
    int suggestionId,
  ) async {
    final current = await aiRepository
        .claimPendingSuggestionForExternalHandoff(suggestionId);
    if (current == null) {
      return const SuggestionExecutionResult(
        applied: false,
        message: 'This suggestion is no longer current or available.',
      );
    }

    try {
      final note = await notesRepository.getNoteById(current.sourceNoteId);
      final payload = EventHandoffPayloadBuilder.build(
        title: current.title,
        suggestionDetails: current.details,
        extractedText: current.extractedText,
        startAt: current.startAt,
        dueAt: current.dueAt,
        endAt: current.endAt,
        sourceNoteRefinedText: note?.refinedText,
        sourceNoteOriginalText: note?.originalText,
      );
      final handoff = await calendarHandoffService.openCreateEvent(
        title: payload.title,
        description: payload.description,
        startAt: payload.startAt,
        endAt: payload.endAt,
        isAllDay: payload.isAllDay,
      );
      if (!handoff.editorOpened) {
        final definitelyNotOpened = handoff.reason == 'calendar_unavailable' ||
            handoff.reason == 'unsupported_platform';
        if (definitelyNotOpened) {
          await aiRepository.releaseExternalSuggestionHandoffClaim(current.id);
        } else {
          await aiRepository.failExternalSuggestionHandoffClaim(current.id);
        }
        return const SuggestionExecutionResult(
          applied: false,
          message: 'Calendar editor could not be opened.',
        );
      }

      final completed = await aiRepository.completeExternalSuggestionHandoff(
        current.id,
        appliedEntityType:
            handoff.saveVerified ? 'calendar_event' : 'calendar_editor_opened',
        externalRef: handoff.externalRef,
      );
      if (!completed) {
        return const SuggestionExecutionResult(
          applied: true,
          message:
              'Calendar editor opened; saving is not verified and the local record could not be finalized.',
        );
      }
      return SuggestionExecutionResult(
        applied: true,
        message: handoff.saveVerified
            ? 'Calendar event saved.'
            : 'Calendar editor opened; saving is not verified.',
      );
    } catch (_) {
      await aiRepository.failExternalSuggestionHandoffClaim(current.id);
      rethrow;
    }
  }

  Future<SuggestionExecutionResult> _applyInternalSuggestion<T>(
    int suggestionId, {
    required AiSuggestionKind expectedKind,
    required Future<AiSuggestionApplyEffect<T>> Function(
      AiSuggestionEntry suggestion,
    ) applySideEffect,
    required String Function(T value) successMessage,
  }) async {
    final effect = await aiRepository.applyPendingSuggestionAtomically<T>(
      suggestionId,
      applySideEffect: (current) {
        if (AiSuggestionKind.fromValue(current.kind) != expectedKind) {
          throw StateError('Suggestion kind changed before application.');
        }
        return applySideEffect(current);
      },
    );
    if (effect == null) {
      return const SuggestionExecutionResult(
        applied: false,
        message: 'This suggestion is no longer current or available.',
      );
    }
    return SuggestionExecutionResult(
      applied: true,
      message: successMessage(effect.value),
    );
  }

  TaskPlacement _resolveTaskPlacement(AiSuggestionEntry suggestion) {
    final metadata =
        AiSuggestionDraft.decodeMetadataJson(suggestion.metadataJson);
    final destination = AiSuggestionDraft.normalizeTaskBucketValue(
          metadata['task_bucket'],
        ) ??
        suggestion.suggestedDestination?.trim().toLowerCase();
    if (destination == TaskPlacement.today.value) return TaskPlacement.today;
    if (destination == TaskPlacement.week.value) return TaskPlacement.week;
    if (destination == TaskPlacement.scheduled.value) {
      return TaskPlacement.scheduled;
    }
    if (destination == TaskPlacement.backlog.value) {
      return TaskPlacement.today;
    }

    final dueAt = suggestion.dueAt ?? suggestion.startAt;
    if (dueAt == null) {
      return TaskPlacement.today;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueAt.year, dueAt.month, dueAt.day);
    if (dueDay == today) {
      return TaskPlacement.today;
    }
    if (dueDay.isAfter(today) &&
        dueDay.isBefore(today.shiftCalendarDays(7))) {
      return TaskPlacement.week;
    }

    return TaskPlacement.scheduled;
  }
}
