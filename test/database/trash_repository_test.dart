import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/database/trash_repository.dart';

void main() {
  late AppDatabase db;
  late NotesRepository notesRepository;
  late TasksRepository tasksRepository;
  late RoutinesRepository routinesRepository;
  late TrashRepository trashRepository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    notesRepository = NotesRepository(db);
    tasksRepository = TasksRepository(db);
    routinesRepository = RoutinesRepository(db);
    trashRepository = TrashRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('purgeExpiredTrash removes items older than 30 days', () async {
    final old = DateTime.utc(2026, 5, 1, 9);
    final recent = DateTime.utc(2026, 5, 20, 9);
    final now = DateTime.utc(2026, 6, 4, 12);

    final oldNoteId = await notesRepository.addNote(
      'Old note',
      'body',
      trashedAt: old,
    );
    final recentNoteId = await notesRepository.addNote(
      'Recent note',
      'body',
      trashedAt: recent,
    );

    final oldTaskId = await tasksRepository.addTask(title: 'Old task');
    await tasksRepository.moveTaskToTrash(oldTaskId, now: old);
    final recentTaskId = await tasksRepository.addTask(title: 'Recent task');
    await tasksRepository.moveTaskToTrash(recentTaskId, now: recent);

    final oldRoutineId = await routinesRepository.addRoutine(title: 'Old routine');
    await routinesRepository.moveRoutineToTrash(oldRoutineId, now: old);
    final recentRoutineId =
        await routinesRepository.addRoutine(title: 'Recent routine');
    await routinesRepository.moveRoutineToTrash(recentRoutineId, now: recent);

    final noteId = await notesRepository.addNote('Suggestion note', 'body');
    final oldSuggestionId = await db.into(db.aiSuggestions).insert(
          AiSuggestionsCompanion.insert(
            sourceNoteId: noteId,
            noteRevision: 1,
            kind: 'task',
            title: 'Old suggestion',
            trashedAt: Value(old),
          ),
        );
    final recentSuggestionId = await db.into(db.aiSuggestions).insert(
          AiSuggestionsCompanion.insert(
            sourceNoteId: noteId,
            noteRevision: 1,
            kind: 'task',
            title: 'Recent suggestion',
            trashedAt: Value(recent),
          ),
        );

    final result = await trashRepository.purgeExpiredTrash(now: now);

    expect(result.notes, 1);
    expect(result.tasks, 1);
    expect(result.routines, 1);
    expect(result.suggestions, 1);

    expect(await notesRepository.getNoteById(oldNoteId), isNull);
    expect(await notesRepository.getNoteById(recentNoteId), isNotNull);
    expect(await tasksRepository.getTaskById(oldTaskId), isNull);
    expect(await tasksRepository.getTaskById(recentTaskId), isNotNull);
    expect(await routinesRepository.getRoutineById(oldRoutineId), isNull);
    expect(await routinesRepository.getRoutineById(recentRoutineId), isNotNull);
    expect(
      await (db.select(db.aiSuggestions)
            ..where((t) => t.id.equals(oldSuggestionId)))
          .getSingleOrNull(),
      isNull,
    );
    expect(
      await (db.select(db.aiSuggestions)
            ..where((t) => t.id.equals(recentSuggestionId)))
          .getSingleOrNull(),
      isNotNull,
    );
  });
}
