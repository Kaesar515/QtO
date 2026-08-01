import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_suggestion_executor.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_status.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/platform/calendar_handoff_service.dart';

class _NoopCalendarHandoffService extends CalendarHandoffService {
  const _NoopCalendarHandoffService();

  @override
  Future<CalendarHandoffResult> openCreateEvent({
    required String title,
    String? description,
    DateTime? startAt,
    DateTime? endAt,
    bool isAllDay = false,
  }) async {
    return const CalendarHandoffResult(editorOpened: false);
  }
}

class _ControllableCalendarHandoffService extends CalendarHandoffService {
  _ControllableCalendarHandoffService(this.release);

  final Future<void> release;
  int openCalls = 0;

  @override
  Future<CalendarHandoffResult> openCreateEvent({
    required String title,
    String? description,
    DateTime? startAt,
    DateTime? endAt,
    bool isAllDay = false,
  }) async {
    openCalls += 1;
    await release;
    return const CalendarHandoffResult(
      editorOpened: true,
      saveVerified: false,
      reason: 'editor_opened_save_unverified',
    );
  }
}

class _FailingTasksRepository extends TasksRepository {
  _FailingTasksRepository(super.db);

  @override
  Future<int> addTask({
    int? sourceNoteId,
    required String title,
    String? details,
    DateTime? dueAt,
    DateTime? reminderAt,
    String status = 'pending',
    String? category,
    TaskPlacement? placement,
    TaskPriority priority = TaskPriority.important,
  }) async {
    await super.addTask(
      sourceNoteId: sourceNoteId,
      title: title,
      details: details,
      dueAt: dueAt,
      reminderAt: reminderAt,
      status: status,
      category: category,
      placement: placement,
      priority: priority,
    );
    throw StateError('simulated interrupted task insert');
  }
}

AiSuggestionExecutor _buildExecutor(
  AppDatabase db, {
  TasksRepository? tasksRepository,
  CalendarHandoffService calendarHandoffService =
      const _NoopCalendarHandoffService(),
}) {
  return AiSuggestionExecutor(
    aiRepository: AiRepository(db),
    tasksRepository: tasksRepository ?? TasksRepository(db),
    routinesRepository: RoutinesRepository(db),
    notesRepository: NotesRepository(db),
    calendarHandoffService: calendarHandoffService,
  );
}

Future<AiSuggestionEntry> _insertSuggestion(
  AppDatabase db, {
  required int noteId,
  required int noteRevision,
  required String kind,
  required String title,
}) async {
  final id = await db.into(db.aiSuggestions).insert(
        AiSuggestionsCompanion.insert(
          sourceNoteId: noteId,
          noteRevision: noteRevision,
          kind: kind,
          title: title,
        ),
      );
  return (db.select(db.aiSuggestions)..where((row) => row.id.equals(id)))
      .getSingle();
}

Future<int> _insertNote(
  AppDatabase db, {
  int revision = 1,
  DateTime? trashedAt,
}) {
  return db.into(db.notes).insert(
        NotesCompanion.insert(
          title: 'Source note',
          originalText: 'Original private text',
          aiRevision: Value(revision),
          trashedAt: Value(trashedAt),
        ),
      );
}

void main() {
  group('AI suggestion durable idempotency', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('two concurrent task applies create exactly one task', () async {
      final noteId = await _insertNote(db);
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'task',
        title: 'Buy milk',
      );
      final executor = _buildExecutor(db);

      final results = await Future.wait([
        executor.applySuggestion(suggestion),
        executor.applySuggestion(suggestion),
      ]);
      final tasks = await db.select(db.tasks).get();
      final stored = await (db.select(db.aiSuggestions)
            ..where((row) => row.id.equals(suggestion.id)))
          .getSingle();

      expect(results.where((result) => result.applied), hasLength(1));
      expect(tasks, hasLength(1));
      expect(stored.status, AiSuggestionStatus.applied.value);
      expect(stored.appliedEntityId, tasks.single.id);
    });

    test('two concurrent routine applies create exactly one routine', () async {
      final noteId = await _insertNote(db);
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'routine',
        title: 'Stretch',
      );
      final executor = _buildExecutor(db);

      final results = await Future.wait([
        executor.applySuggestion(suggestion),
        executor.applySuggestion(suggestion),
      ]);
      final routines = await db.select(db.routineItems).get();

      expect(results.where((result) => result.applied), hasLength(1));
      expect(routines, hasLength(1));
    });

    test('concurrent label applies merge the label once', () async {
      final noteId = await _insertNote(db);
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'label',
        title: 'Study',
      );
      final executor = _buildExecutor(db);

      final results = await Future.wait([
        executor.applySuggestion(suggestion),
        executor.applySuggestion(suggestion),
      ]);
      final notesRepository = NotesRepository(db);
      final note = await notesRepository.getNoteById(noteId);

      expect(results.where((result) => result.applied), hasLength(1));
      expect(
        notesRepository
            .labelsForNote(note!)
            .where((label) => label.toLowerCase() == 'study'),
        hasLength(1),
      );
    });

    test('two concurrent event applies open exactly one calendar editor',
        () async {
      final noteId = await _insertNote(db);
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'event',
        title: 'Team meeting',
      );
      final release = Completer<void>();
      final calendar = _ControllableCalendarHandoffService(release.future);
      final executor = _buildExecutor(
        db,
        calendarHandoffService: calendar,
      );

      final first = executor.applySuggestion(suggestion);
      await Future<void>.delayed(Duration.zero);
      final second = executor.applySuggestion(suggestion);
      await Future<void>.delayed(Duration.zero);
      release.complete();
      final results = await Future.wait([first, second]);
      final stored = await (db.select(db.aiSuggestions)
            ..where((row) => row.id.equals(suggestion.id)))
          .getSingle();

      expect(calendar.openCalls, 1);
      expect(results.where((result) => result.applied), hasLength(1));
      expect(stored.status, AiSuggestionStatus.applied.value);
      expect(stored.appliedEntityType, 'calendar_editor_opened');
    });

    test('already applied suggestion cannot create another entity', () async {
      final noteId = await _insertNote(db);
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'task',
        title: 'Buy milk',
      );
      final executor = _buildExecutor(db);

      final first = await executor.applySuggestion(suggestion);
      final second = await executor.applySuggestion(suggestion);

      expect(first.applied, isTrue);
      expect(second.applied, isFalse);
      expect(await db.select(db.tasks).get(), hasLength(1));
    });

    test('stale suggestion creates nothing', () async {
      final noteId = await _insertNote(db, revision: 2);
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'task',
        title: 'Outdated task',
      );

      final result = await _buildExecutor(db).applySuggestion(suggestion);
      final stored = await (db.select(db.aiSuggestions)
            ..where((row) => row.id.equals(suggestion.id)))
          .getSingle();

      expect(result.applied, isFalse);
      expect(await db.select(db.tasks).get(), isEmpty);
      expect(stored.status, AiSuggestionStatus.pending.value);
    });

    test('suggestion for a trashed note creates nothing', () async {
      final noteId = await _insertNote(
        db,
        trashedAt: DateTime.utc(2026, 7, 31),
      );
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'task',
        title: 'Hidden task',
      );

      final result = await _buildExecutor(db).applySuggestion(suggestion);

      expect(result.applied, isFalse);
      expect(await db.select(db.tasks).get(), isEmpty);
    });

    test('failed side effect rolls back claim and stays retryable', () async {
      final noteId = await _insertNote(db);
      final suggestion = await _insertSuggestion(
        db,
        noteId: noteId,
        noteRevision: 1,
        kind: 'task',
        title: 'Retry task',
      );
      final executor = _buildExecutor(
        db,
        tasksRepository: _FailingTasksRepository(db),
      );

      final result = await executor.applySuggestion(suggestion);
      final stored = await (db.select(db.aiSuggestions)
            ..where((row) => row.id.equals(suggestion.id)))
          .getSingle();

      expect(result.applied, isFalse);
      expect(await db.select(db.tasks).get(), isEmpty);
      expect(stored.status, AiSuggestionStatus.pending.value);
    });
  });

  test('interrupted apply remains retryable after database restart', () async {
    final tempDirectory = await Directory.systemTemp.createTemp(
      'mind-flow-suggestion-idempotency-',
    );
    final databaseFile = File('${tempDirectory.path}/mind-flow.sqlite');
    AppDatabase? database;

    try {
      database = AppDatabase.forTesting(NativeDatabase(databaseFile));
      final noteId = await _insertNote(database);
      final suggestion = await _insertSuggestion(
        database,
        noteId: noteId,
        noteRevision: 1,
        kind: 'task',
        title: 'Restart-safe task',
      );
      final interrupted = _buildExecutor(
        database,
        tasksRepository: _FailingTasksRepository(database),
      );

      expect((await interrupted.applySuggestion(suggestion)).applied, isFalse);
      await database.close();
      database = null;

      database = AppDatabase.forTesting(NativeDatabase(databaseFile));
      final repository = AiRepository(database);
      final reloaded = await repository.getSuggestionById(suggestion.id);
      final retryResult = await _buildExecutor(database).applySuggestion(
        reloaded!,
      );

      expect(retryResult.applied, isTrue);
      expect(await database.select(database.tasks).get(), hasLength(1));
    } finally {
      await database?.close();
      if (await tempDirectory.exists()) {
        await tempDirectory.delete(recursive: true);
      }
    }
  });
}
