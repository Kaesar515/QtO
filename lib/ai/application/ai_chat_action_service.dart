import 'package:mind_flow/domain/calendar_date.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/event_handoff_payload_builder.dart';
import 'package:mind_flow/ai/domain/ai_disabled_exception.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';
import 'package:mind_flow/ui/state/ai_mode_preferences.dart';

final aiChatActionHandlerProvider = Provider<ChatActionHandler>((ref) {
  return AiChatActionService(
    aiNoteProcessor: ref.watch(aiNoteProcessorProvider),
    notesRepository: ref.watch(notesRepositoryProvider),
    tasksRepository: ref.watch(tasksRepositoryProvider),
    routinesRepository: ref.watch(routinesRepositoryProvider),
    calendarHandoffService: ref.watch(calendarHandoffServiceProvider),
    commandDetector: CommandDetector(),
    aiEnabledResolver: () => ref.read(aiWorkAllowedProvider),
  );
});

abstract interface class ChatActionHandler {
  Future<AiChatActionResult?> tryHandleActionRequest(String userMessage);
}

class AiChatActionResult {
  final String message;
  final AiChatActionStatus status;
  final String? actionKind;
  final int appliedCount;

  const AiChatActionResult({
    required this.message,
    required this.status,
    this.actionKind,
    this.appliedCount = 0,
  });
}

enum AiChatActionStatus {
  executed,
  rejected,
  parseFailure,
}

enum _ChatActionKind {
  note,
  task,
  routine,
  event,
}

class _ChatActionMatch {
  final _ChatActionKind kind;
  final String content;
  final AiCommandIntent? commandIntent;

  const _ChatActionMatch({
    required this.kind,
    required this.content,
    this.commandIntent,
  });
}

class AiChatActionService implements ChatActionHandler {
  static const _defaultNewNoteTitle = 'New Note';
  static final RegExp _optionalLead = RegExp(
    r'^(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+)?(?:please\s+)?',
    caseSensitive: false,
  );
  static final RegExp _notePattern = RegExp(
    r'^(?:create|add|make|save|write)\s+(?:me\s+)?(?:a\s+|an\s+)?note\b[:\s-]*(.*)$',
    caseSensitive: false,
  );
  static final RegExp _taskListPattern = RegExp(
    r'^(?:add|put)\s+(.*)\s+(?:to|on)\s+(?:my\s+)?(?:task|tasks|task list)\b$',
    caseSensitive: false,
  );
  static final RegExp _taskPattern = RegExp(
    r'^(?:create|add|make)\s+(?:me\s+)?(?:a\s+|an\s+)?(?:task|todo|to-do|reminder)\b[:\s-]*(.*)$',
    caseSensitive: false,
  );
  static final RegExp _taskAsPattern = RegExp(
    r'^(.*)\s+(?:as|into)\s+(?:a\s+)?(?:task|todo|to-do|reminder)\b$',
    caseSensitive: false,
  );
  static final RegExp _routineListPattern = RegExp(
    r'^(?:add|put)\s+(.*)\s+(?:to|into|on)\s+(?:my\s+)?(?:routine|routines|habit|habits)\b$',
    caseSensitive: false,
  );
  static final RegExp _routinePattern = RegExp(
    r'^(?:create|add|make|start)\s+(?:me\s+)?(?:a\s+|an\s+)?(?:routine|habit)\b[:\s-]*(.*)$',
    caseSensitive: false,
  );
  static final RegExp _routineAsPattern = RegExp(
    r'^(.*)\s+(?:as|into)\s+(?:a\s+)?(?:routine|habit)\b$',
    caseSensitive: false,
  );
  static final RegExp _eventPattern = RegExp(
    r'^(?:create|add|make|schedule)\s+(?:me\s+)?(?:an\s+|a\s+)?event\b[:\s-]*(.*)$',
    caseSensitive: false,
  );
  static final RegExp _calendarPattern = RegExp(
    r'^(?:add|put|schedule)\s+(.*)\s+(?:to|on)\s+(?:my\s+)?calendar$',
    caseSensitive: false,
  );
  static final RegExp _eventAsPattern = RegExp(
    r'^(.*)\s+(?:as|into)\s+(?:an\s+|a\s+)?event\b$',
    caseSensitive: false,
  );

  final AiNoteProcessor aiNoteProcessor;
  final NotesRepository notesRepository;
  final TasksRepository tasksRepository;
  final RoutinesRepository routinesRepository;
  final CalendarHandoffService calendarHandoffService;
  final CommandDetector commandDetector;
  final bool Function() aiEnabledResolver;

  AiChatActionService({
    required this.aiNoteProcessor,
    required this.notesRepository,
    required this.tasksRepository,
    required this.routinesRepository,
    required this.calendarHandoffService,
    required this.commandDetector,
    bool Function()? aiEnabledResolver,
  }) : aiEnabledResolver = aiEnabledResolver ?? (() => true);

  void _throwIfAiDisabled() {
    if (!aiEnabledResolver()) {
      throw const AiDisabledException();
    }
  }

  @override
  Future<AiChatActionResult?> tryHandleActionRequest(String userMessage) async {
    _throwIfAiDisabled();
    final match = _detectAction(userMessage);
    if (match == null) return null;

    switch (match.kind) {
      case _ChatActionKind.note:
        return _createNote(match.content);
      case _ChatActionKind.task:
        return _createStructuredItems(
          content: match.content,
          commandIntent: AiCommandIntent.makeTask,
          kind: AiSuggestionKind.task,
        );
      case _ChatActionKind.routine:
        return _createStructuredItems(
          content: match.content,
          commandIntent: AiCommandIntent.makeRoutine,
          kind: AiSuggestionKind.routine,
        );
      case _ChatActionKind.event:
        return _createStructuredItems(
          content: match.content,
          commandIntent: match.commandIntent ?? AiCommandIntent.makeEvent,
          kind: AiSuggestionKind.event,
        );
    }
  }

  _ChatActionMatch? _detectAction(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final trailing = commandDetector.detect(trimmed);
    final trailingContent = (trailing['content'] as String?)?.trim() ?? '';
    final trailingIntent = trailing['intent'] is AiCommandIntent
        ? trailing['intent'] as AiCommandIntent
        : AiCommandIntent.none;
    if (!trailingIntent.isNone && trailingContent.isNotEmpty) {
      return switch (trailingIntent) {
        AiCommandIntent.makeTask => _ChatActionMatch(
            kind: _ChatActionKind.task,
            content: trailingContent,
          ),
        AiCommandIntent.makeRoutine => _ChatActionMatch(
            kind: _ChatActionKind.routine,
            content: trailingContent,
          ),
        AiCommandIntent.makeEvent => _ChatActionMatch(
            kind: _ChatActionKind.event,
            content: trailingContent,
            commandIntent: AiCommandIntent.makeEvent,
          ),
        AiCommandIntent.addToCalendar => _ChatActionMatch(
            kind: _ChatActionKind.event,
            content: trailingContent,
            commandIntent: AiCommandIntent.addToCalendar,
          ),
        _ => null,
      };
    }

    final normalized = trimmed.replaceFirst(_optionalLead, '').trimLeft();

    final noteMatch = _notePattern.firstMatch(normalized);
    if (noteMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.note,
        content: _cleanNoteContent(noteMatch.group(1)),
      );
    }

    final taskMatch = _taskPattern.firstMatch(normalized);
    if (taskMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.task,
        content: _cleanActionContent(taskMatch.group(1)),
      );
    }

    final taskListMatch = _taskListPattern.firstMatch(normalized);
    if (taskListMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.task,
        content: _cleanActionContent(taskListMatch.group(1)),
      );
    }

    final taskAsMatch = _taskAsPattern.firstMatch(normalized);
    if (taskAsMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.task,
        content: _cleanActionContent(taskAsMatch.group(1)),
      );
    }

    final routineMatch = _routinePattern.firstMatch(normalized);
    if (routineMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.routine,
        content: _cleanActionContent(routineMatch.group(1)),
      );
    }

    final routineListMatch = _routineListPattern.firstMatch(normalized);
    if (routineListMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.routine,
        content: _cleanActionContent(routineListMatch.group(1)),
      );
    }

    final routineAsMatch = _routineAsPattern.firstMatch(normalized);
    if (routineAsMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.routine,
        content: _cleanActionContent(routineAsMatch.group(1)),
      );
    }

    final eventMatch = _eventPattern.firstMatch(normalized);
    if (eventMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.event,
        content: _cleanActionContent(eventMatch.group(1)),
        commandIntent: AiCommandIntent.makeEvent,
      );
    }

    final calendarMatch = _calendarPattern.firstMatch(normalized);
    if (calendarMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.event,
        content: _cleanActionContent(calendarMatch.group(1)),
        commandIntent: AiCommandIntent.addToCalendar,
      );
    }

    final eventAsMatch = _eventAsPattern.firstMatch(normalized);
    if (eventAsMatch != null) {
      return _ChatActionMatch(
        kind: _ChatActionKind.event,
        content: _cleanActionContent(eventAsMatch.group(1)),
        commandIntent: AiCommandIntent.makeEvent,
      );
    }

    return null;
  }

  Future<AiChatActionResult> _createNote(String content) async {
    _throwIfAiDisabled();
    final normalized = content.trim();
    if (normalized.isEmpty) {
      return const AiChatActionResult(
        message:
            'Tell me what note text to save after asking to create a note.',
        status: AiChatActionStatus.rejected,
        actionKind: 'note',
      );
    }

    final noteId = await notesRepository.addNote(
      _defaultNewNoteTitle,
      normalized,
      aiStatus: AiNoteStatus.queued,
    );
    unawaited(aiNoteProcessor.queueAndProcess(noteId));

    return const AiChatActionResult(
      message:
          'Note created. It will appear in Notes and the AI will refine it there.',
      status: AiChatActionStatus.executed,
      actionKind: 'note',
      appliedCount: 1,
    );
  }

  Future<AiChatActionResult> _createStructuredItems({
    required String content,
    required AiCommandIntent commandIntent,
    required AiSuggestionKind kind,
  }) async {
    _throwIfAiDisabled();
    final normalized = content.trim();
    if (normalized.isEmpty) {
      return AiChatActionResult(
        message: _missingDetailsMessage(kind),
        status: AiChatActionStatus.rejected,
        actionKind: kind.value,
      );
    }

    final result = await aiNoteProcessor.interpretExplicitAction(
      text: normalized,
      commandIntent: commandIntent,
      requestedTitle: 'Chat Action',
    );
    if (!result.isSuccess) {
      return AiChatActionResult(
        message: result.error?.trim().isNotEmpty == true
            ? 'I could not create that yet: ${result.error!.trim()}'
            : 'I could not create that yet.',
        status: AiChatActionStatus.parseFailure,
        actionKind: kind.value,
      );
    }

    final suggestions = result.suggestions
        .where((item) => item.kind == kind)
        .toList(growable: false);
    if (suggestions.isEmpty) {
      return AiChatActionResult(
        message: _unsupportedActionMessage(kind),
        status: AiChatActionStatus.rejected,
        actionKind: kind.value,
      );
    }

    switch (kind) {
      case AiSuggestionKind.task:
        for (final suggestion in suggestions) {
          await tasksRepository.addTask(
            title: suggestion.title,
            details: suggestion.details,
            dueAt: suggestion.dueAt ?? suggestion.startAt,
            category: suggestion.category?.value,
            priority: suggestion.taskPriority ?? TaskPriority.important,
            placement: _resolveTaskPlacement(suggestion),
          );
        }
        return AiChatActionResult(
          message: suggestions.length == 1
              ? 'Task created: ${suggestions.first.title}.'
              : '${suggestions.length} tasks created.',
          status: AiChatActionStatus.executed,
          actionKind: kind.value,
          appliedCount: suggestions.length,
        );
      case AiSuggestionKind.routine:
        for (final suggestion in suggestions) {
          await routinesRepository.addRoutine(
            title: suggestion.title,
            details: suggestion.details,
            repeatPattern: suggestion.repeatPattern ?? 'daily',
            repeatDaysCsv: encodeRoutineRepeatDaysCsv(suggestion.repeatDays),
          );
        }
        return AiChatActionResult(
          message: suggestions.length == 1
              ? 'Routine created: ${suggestions.first.title}.'
              : '${suggestions.length} routines created.',
          status: AiChatActionStatus.executed,
          actionKind: kind.value,
          appliedCount: suggestions.length,
        );
      case AiSuggestionKind.event:
        final suggestion = suggestions.first;
        final payload = EventHandoffPayloadBuilder.build(
          title: suggestion.title,
          suggestionDetails: suggestion.details,
          extractedText: suggestion.extractedText,
          startAt: suggestion.startAt,
          dueAt: suggestion.dueAt,
          endAt: suggestion.endAt,
        );
        final handoff = await calendarHandoffService.openCreateEvent(
          title: payload.title,
          description: payload.description,
          startAt: payload.startAt,
          endAt: payload.endAt,
          isAllDay: payload.isAllDay,
        );
        return AiChatActionResult(
          message: handoff.editorOpened
              ? 'Calendar handoff opened for ${suggestion.title}.'
              : 'I prepared the event details, but the calendar handoff did not complete.',
          status: handoff.editorOpened
              ? AiChatActionStatus.executed
              : AiChatActionStatus.rejected,
          actionKind: kind.value,
          appliedCount: handoff.editorOpened ? 1 : 0,
        );
      case AiSuggestionKind.label:
        return const AiChatActionResult(
          message: 'Label creation from chat is not supported yet.',
          status: AiChatActionStatus.rejected,
          actionKind: 'label',
        );
    }
  }

  String _cleanNoteContent(String? raw) {
    return (raw ?? '')
        .trim()
        .replaceFirst(
            RegExp(r'^(?:about|that says|saying|with)\s+',
                caseSensitive: false),
            '')
        .trim();
  }

  String _cleanActionContent(String? raw) {
    final normalized = (raw ?? '')
        .trim()
        .replaceFirst(RegExp(r'^(?:to|for)\s+', caseSensitive: false), '')
        .trim();
    return normalized.replaceFirst(RegExp(r'[.?!]+\s*$'), '').trim();
  }

  String _missingDetailsMessage(AiSuggestionKind kind) {
    switch (kind) {
      case AiSuggestionKind.task:
        return 'Tell me the task details after asking to create a task.';
      case AiSuggestionKind.routine:
        return 'Tell me the routine details after asking to create a routine.';
      case AiSuggestionKind.event:
        return 'Tell me the event details after asking to create an event.';
      case AiSuggestionKind.label:
        return 'Tell me the label details after asking to create a label.';
    }
  }

  String _unsupportedActionMessage(AiSuggestionKind kind) {
    switch (kind) {
      case AiSuggestionKind.task:
        return 'I could not turn that into a task yet.';
      case AiSuggestionKind.routine:
        return 'I could not turn that into a routine yet.';
      case AiSuggestionKind.event:
        return 'I could not turn that into an event yet.';
      case AiSuggestionKind.label:
        return 'I could not turn that into a label yet.';
    }
  }

  TaskPlacement _resolveTaskPlacement(AiSuggestionDraft suggestion) {
    final destination = suggestion.taskBucket?.value ??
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
    if (dueAt == null) return TaskPlacement.today;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueAt.year, dueAt.month, dueAt.day);
    if (dueDay == today) return TaskPlacement.today;
    if (dueDay.isAfter(today) &&
        dueDay.isBefore(today.shiftCalendarDays(7))) {
      return TaskPlacement.week;
    }

    return TaskPlacement.scheduled;
  }
}
