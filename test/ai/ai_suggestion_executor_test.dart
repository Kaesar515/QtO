import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_draft.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';

class _FakeCalendarHandoffService extends CalendarHandoffService {
  const _FakeCalendarHandoffService();

  static String? lastTitle;
  static String? lastDescription;
  static DateTime? lastStartAt;
  static DateTime? lastEndAt;
  static bool? lastIsAllDay;

  static void reset() {
    lastTitle = null;
    lastDescription = null;
    lastStartAt = null;
    lastEndAt = null;
    lastIsAllDay = null;
  }

  @override
  Future<CalendarHandoffResult> openCreateEvent({
    required String title,
    String? description,
    DateTime? startAt,
    DateTime? endAt,
    bool isAllDay = false,
  }) async {
    lastTitle = title;
    lastDescription = description;
    lastStartAt = startAt;
    lastEndAt = endAt;
    lastIsAllDay = isAllDay;
    return const CalendarHandoffResult(
      editorOpened: true,
      saveVerified: false,
      reason: 'editor_opened_save_unverified',
    );
  }
}

void main() {
  group('AiSuggestionExecutor', () {
    late AppDatabase db;
    late AiSuggestionExecutor executor;
    late AiRepository aiRepository;
    late TasksRepository tasksRepository;
    late RoutinesRepository routinesRepository;
    late NotesRepository notesRepository;

    setUp(() {
      _FakeCalendarHandoffService.reset();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      aiRepository = AiRepository(db);
      tasksRepository = TasksRepository(db);
      routinesRepository = RoutinesRepository(db);
      notesRepository = NotesRepository(db);
      executor = AiSuggestionExecutor(
        aiRepository: aiRepository,
        tasksRepository: tasksRepository,
        routinesRepository: routinesRepository,
        notesRepository: notesRepository,
        calendarHandoffService: const _FakeCalendarHandoffService(),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('applies task suggestion metadata into task priority and placement',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'urgent buy milk',
        aiRevision: 1,
      );
      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'task',
              title: 'Buy milk',
              suggestedDestination: const Value('today'),
              metadataJson: Value(
                AiSuggestionDraft.buildMetadataJson(
                  taskPriority: TaskPriority.mustDo,
                  taskBucket: AiSuggestionDraft.parseTaskBucket('today'),
                ),
              ),
            ),
          );

      final suggestion = await aiRepository.getSuggestionById(suggestionId);
      final result = await executor.applySuggestion(suggestion!);
      final tasks = await tasksRepository.watchAllTasks().first;

      expect(result.applied, isTrue);
      expect(tasks, hasLength(1));
      expect(tasks.single.priority, TaskPriority.mustDo.value);
      expect(tasks.single.placement, 'today');
    });

    test('applies routine repeat days from suggestion metadata', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'stretch every monday friday',
        aiRevision: 1,
      );
      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'routine',
              title: 'Stretch',
              repeatPattern: const Value('selected_days'),
              metadataJson: Value(
                AiSuggestionDraft.buildMetadataJson(
                  repeatDays: const <int>[1, 5],
                ),
              ),
            ),
          );

      final suggestion = await aiRepository.getSuggestionById(suggestionId);
      final result = await executor.applySuggestion(suggestion!);
      final routines = await routinesRepository.watchAllActiveRoutines().first;

      expect(result.applied, isTrue);
      expect(routines, hasLength(1));
      expect(routines.single.repeatPattern, 'selected_days');
      expect(routines.single.repeatDaysCsv, '1,5');
    });

    test(
        'applies confirmed label color hint only when note has no manual color',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'study notes',
        aiRevision: 1,
      );
      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'label',
              title: 'Study',
              category: const Value('study'),
              metadataJson: Value(
                AiSuggestionDraft.buildMetadataJson(colorIndex: 4),
              ),
            ),
          );

      final suggestion = await aiRepository.getSuggestionById(suggestionId);
      final result = await executor.applySuggestion(suggestion!);
      final note = await notesRepository.getNoteById(noteId);

      expect(result.applied, isTrue);
      expect(note, isNotNull);
      expect(note!.colorIndex, 4);
      expect(notesRepository.labelsForNote(note), contains('Study'));
    });

    test(
        'repairs missing event time from note text and passes note body to calendar',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10 am with Diana',
        aiRevision: 1,
      );
      await notesRepository.updateNote(
        (await notesRepository.getNoteById(noteId))!.copyWith(
          refinedText: const Value('Meeting tomorrow at 10 am with Diana'),
        ),
      );

      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'event',
              title: 'Meeting at 10',
              extractedText: const Value('meeting tomorrow at 10 am'),
            ),
          );

      final suggestion = await aiRepository.getSuggestionById(suggestionId);
      final result = await executor.applySuggestion(suggestion!);
      final stored = await aiRepository.getSuggestionById(suggestionId);

      expect(result.applied, isTrue);
      expect(
        result.message,
        'Calendar editor opened; saving is not verified.',
      );
      expect(stored!.appliedEntityType, 'calendar_editor_opened');
      expect(_FakeCalendarHandoffService.lastTitle, 'Meeting at 10');
      expect(_FakeCalendarHandoffService.lastDescription,
          contains('Meeting tomorrow at 10 am with Diana'));
      expect(_FakeCalendarHandoffService.lastStartAt, isNotNull);
      expect(_FakeCalendarHandoffService.lastStartAt!.hour, 10);
      expect(_FakeCalendarHandoffService.lastStartAt!.minute, 0);
      expect(_FakeCalendarHandoffService.lastEndAt, isNotNull);
      expect(
        _FakeCalendarHandoffService.lastEndAt,
        _FakeCalendarHandoffService.lastStartAt!.add(const Duration(hours: 1)),
      );
      expect(_FakeCalendarHandoffService.lastIsAllDay, isFalse);
    });

    test('passes all-day event payload when only a calendar date is available',
        () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'company offsite on 30/12/2026',
        aiRevision: 1,
      );
      await notesRepository.updateNote(
        (await notesRepository.getNoteById(noteId))!.copyWith(
          refinedText: const Value('Company offsite on 30/12/2026'),
        ),
      );

      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'event',
              title: 'Company offsite',
              dueAt: Value(DateTime(2026, 12, 30)),
              metadataJson: Value(
                AiSuggestionDraft.buildMetadataJson(allDay: true),
              ),
            ),
          );

      final suggestion = await aiRepository.getSuggestionById(suggestionId);
      final result = await executor.applySuggestion(suggestion!);

      expect(result.applied, isTrue);
      expect(_FakeCalendarHandoffService.lastStartAt, DateTime(2026, 12, 30));
      expect(_FakeCalendarHandoffService.lastEndAt, DateTime(2026, 12, 31));
      expect(_FakeCalendarHandoffService.lastIsAllDay, isTrue);
    });

    test('does not open the calendar for a stale event suggestion', () async {
      final noteId = await notesRepository.addNote(
        'New Note',
        'meeting tomorrow at 10',
        aiRevision: 2,
      );
      final suggestionId = await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 1,
              kind: 'event',
              title: 'Outdated meeting',
            ),
          );
      final suggestion = await aiRepository.getSuggestionById(suggestionId);

      final result = await executor.applySuggestion(suggestion!);

      expect(result.applied, isFalse);
      expect(_FakeCalendarHandoffService.lastTitle, isNull);
    });
  });
}
