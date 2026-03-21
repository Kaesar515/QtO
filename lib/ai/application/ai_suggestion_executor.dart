import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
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
          final taskId = await tasksRepository.addTask(
            sourceNoteId: suggestion.sourceNoteId,
            title: suggestion.title,
            details: suggestion.details,
            dueAt: suggestion.dueAt ?? suggestion.startAt,
            category: suggestion.category,
            placement: _resolveTaskPlacement(suggestion),
          );
          await aiRepository.markSuggestionApplied(
            suggestion.id,
            appliedEntityType: 'task',
            appliedEntityId: taskId,
          );
          return const SuggestionExecutionResult(
            applied: true,
            message: 'Task created.',
          );
        case AiSuggestionKind.routine:
          final routineId = await routinesRepository.addRoutine(
            sourceNoteId: suggestion.sourceNoteId,
            title: suggestion.title,
            details: suggestion.details,
            repeatPattern: suggestion.repeatPattern ?? 'daily',
          );
          await aiRepository.markSuggestionApplied(
            suggestion.id,
            appliedEntityType: 'routine',
            appliedEntityId: routineId,
          );
          return const SuggestionExecutionResult(
            applied: true,
            message: 'Routine created.',
          );
        case AiSuggestionKind.label:
          final label = (suggestion.category ?? suggestion.title).trim();
          await notesRepository.mergeTags(suggestion.sourceNoteId, [label]);
          await aiRepository.markSuggestionApplied(
            suggestion.id,
            appliedEntityType: 'note_label',
          );
          return SuggestionExecutionResult(
            applied: true,
            message: '"$label" label applied.',
          );
        case AiSuggestionKind.event:
          final handoff = await calendarHandoffService.openCreateEvent(
            title: suggestion.title,
            description: suggestion.details,
            startAt: suggestion.startAt ?? suggestion.dueAt,
            endAt: suggestion.endAt,
          );
          if (!handoff.completed) {
            return const SuggestionExecutionResult(
              applied: false,
              message: 'Calendar handoff canceled.',
            );
          }
          await aiRepository.markSuggestionApplied(
            suggestion.id,
            appliedEntityType: 'calendar_event',
            externalRef: handoff.externalRef,
          );
          return const SuggestionExecutionResult(
            applied: true,
            message: 'Calendar handoff completed.',
          );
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

  TaskPlacement _resolveTaskPlacement(AiSuggestionEntry suggestion) {
    final destination = suggestion.suggestedDestination?.trim().toLowerCase();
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
        dueDay.isBefore(today.add(const Duration(days: 7)))) {
      return TaskPlacement.week;
    }

    return TaskPlacement.scheduled;
  }
}
