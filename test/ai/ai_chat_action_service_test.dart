import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_chat_action_service.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/application/hybrid_safe_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';

class _FakeAiNoteProcessor extends AiNoteProcessor {
  _FakeAiNoteProcessor({
    required AppDatabase db,
    required this.explicitActionResult,
  }) : super(
          aiRepository: AiRepository(db),
          orchestrator: AiOrchestrator(),
          commandDetector: CommandDetector(),
          hybridSafePolicy: const HybridSafePolicy(),
        );

  final AiProcessResult explicitActionResult;
  final List<int> queuedNoteIds = <int>[];
  String? lastExplicitText;
  AiCommandIntent? lastExplicitIntent;

  @override
  Future<AiProcessResult> interpretExplicitAction({
    required String text,
    required AiCommandIntent commandIntent,
    String requestedTitle = 'Chat Action',
  }) async {
    lastExplicitText = text;
    lastExplicitIntent = commandIntent;
    return explicitActionResult;
  }

  @override
  Future<void> queueAndProcess(
    int noteId, {
    bool waitForCompletion = false,
  }) async {
    queuedNoteIds.add(noteId);
  }
}

class _FakeCalendarHandoffService extends CalendarHandoffService {
  const _FakeCalendarHandoffService();

  @override
  Future<CalendarHandoffResult> openCreateEvent({
    required String title,
    String? description,
    DateTime? startAt,
    DateTime? endAt,
  }) async {
    return const CalendarHandoffResult(completed: true);
  }
}

void main() {
  group('AiChatActionService', () {
    late AppDatabase db;
    late NotesRepository notesRepository;
    late TasksRepository tasksRepository;
    late RoutinesRepository routinesRepository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      notesRepository = NotesRepository(db);
      tasksRepository = TasksRepository(db);
      routinesRepository = RoutinesRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('creates a note from explicit chat request and queues note AI', () async {
      final processor = _FakeAiNoteProcessor(
        db: db,
        explicitActionResult: AiProcessResult.success(
          refinedText: 'unused',
        ),
      );
      final service = AiChatActionService(
        aiNoteProcessor: processor,
        notesRepository: notesRepository,
        tasksRepository: tasksRepository,
        routinesRepository: routinesRepository,
        calendarHandoffService: const _FakeCalendarHandoffService(),
        commandDetector: CommandDetector(),
      );

      final result = await service.tryHandleActionRequest(
        'Create a note about offline sync and backup ideas',
      );
      final notes = await notesRepository.watchAllNotes().first;

      expect(result, isNotNull);
      expect(result!.message, contains('Note created'));
      expect(notes, hasLength(1));
      expect(notes.single.originalText, 'offline sync and backup ideas');
      expect(processor.queuedNoteIds, [notes.single.id]);
    });

    test('creates a task from explicit chat request using structured AI extraction', () async {
      final processor = _FakeAiNoteProcessor(
        db: db,
        explicitActionResult: AiProcessResult.success(
          refinedText: 'Buy milk tomorrow',
          commandIntent: AiCommandIntent.makeTask,
          suggestions: const [
            AiSuggestionDraft(
              kind: AiSuggestionKind.task,
              title: 'Buy milk',
              details: 'From the grocery store',
              category: AiCategory.shopping,
              commandIntent: AiCommandIntent.makeTask,
              suggestedDestination: 'today',
              taskPriority: TaskPriority.mustDo,
            ),
          ],
        ),
      );
      final service = AiChatActionService(
        aiNoteProcessor: processor,
        notesRepository: notesRepository,
        tasksRepository: tasksRepository,
        routinesRepository: routinesRepository,
        calendarHandoffService: const _FakeCalendarHandoffService(),
        commandDetector: CommandDetector(),
      );

      final result = await service.tryHandleActionRequest(
        'Can you create a task to buy milk tomorrow?',
      );
      final tasks = await tasksRepository.watchAllTasks().first;

      expect(result, isNotNull);
      expect(result!.message, 'Task created: Buy milk.');
      expect(processor.lastExplicitText, 'buy milk tomorrow');
      expect(processor.lastExplicitIntent, AiCommandIntent.makeTask);
      expect(tasks, hasLength(1));
      expect(tasks.single.title, 'Buy milk');
      expect(tasks.single.details, 'From the grocery store');
      expect(tasks.single.category, AiCategory.shopping.value);
      expect(tasks.single.priority, TaskPriority.mustDo.value);
    });

    test('creates a routine from explicit chat request using structured AI extraction', () async {
      final processor = _FakeAiNoteProcessor(
        db: db,
        explicitActionResult: AiProcessResult.success(
          refinedText: 'Stretch every morning',
          commandIntent: AiCommandIntent.makeRoutine,
          suggestions: const [
            AiSuggestionDraft(
              kind: AiSuggestionKind.routine,
              title: 'Stretch',
              details: 'Every morning',
              category: AiCategory.routine,
              commandIntent: AiCommandIntent.makeRoutine,
              suggestedDestination: 'routine',
              repeatPattern: 'selected_days',
              repeatDays: <int>[1, 3, 5],
            ),
          ],
        ),
      );
      final service = AiChatActionService(
        aiNoteProcessor: processor,
        notesRepository: notesRepository,
        tasksRepository: tasksRepository,
        routinesRepository: routinesRepository,
        calendarHandoffService: const _FakeCalendarHandoffService(),
        commandDetector: CommandDetector(),
      );

      final result = await service.tryHandleActionRequest(
        'Add a routine to stretch every morning',
      );
      final routines = await routinesRepository.watchAllActiveRoutines().first;

      expect(result, isNotNull);
      expect(result!.message, 'Routine created: Stretch.');
      expect(routines, hasLength(1));
      expect(routines.single.title, 'Stretch');
      expect(routines.single.repeatPattern, 'selected_days');
      expect(routines.single.repeatDaysCsv, '1,3,5');
    });
  });
}
