import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';

void main() {
  group('NotesRepository attachments', () {
    late AppDatabase db;
    late NotesRepository repository;
    late Directory tempDirectory;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      tempDirectory = await Directory.systemTemp.createTemp(
        'mindflow_notes_test_',
      );
      repository = NotesRepository(
        db,
        attachmentsDirectoryResolver: () async => tempDirectory,
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempDirectory.exists()) {
        await tempDirectory.delete(recursive: true);
      }
    });

    test('schema includes note_attachments table', () async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'note_attachments'",
          )
          .get();

      expect(rows.single.read<String>('name'), 'note_attachments');
    });

    test('copies attachments into managed note storage', () async {
      final sourceFile = File('${tempDirectory.path}/source.png');
      await sourceFile.writeAsBytes(<int>[0, 1, 2, 3]);

      final noteId = await repository.addNote(
        'Photo note',
        '',
        aiStatus: AiNoteStatus.succeeded,
        attachmentSourcePaths: <String>[sourceFile.path],
      );

      final attachments = await repository.getAttachmentsForNote(noteId);

      expect(attachments, hasLength(1));
      expect(attachments.single.filePath, isNot(sourceFile.path));
      expect(await File(attachments.single.filePath).exists(), isTrue);
    });

    test('appendTextToNote can append attachments without losing text',
        () async {
      final firstFile = File('${tempDirectory.path}/first.png');
      final secondFile = File('${tempDirectory.path}/second.png');
      await firstFile.writeAsBytes(<int>[1, 2, 3]);
      await secondFile.writeAsBytes(<int>[4, 5, 6]);

      final noteId = await repository.addNote(
        'Mixed note',
        'Start here',
        aiStatus: AiNoteStatus.queued,
        attachmentSourcePaths: <String>[firstFile.path],
      );

      final updatedNote = await repository.appendTextToNote(
        noteId: noteId,
        text: 'And continue here',
        attachmentSourcePaths: <String>[secondFile.path],
      );
      final attachments = await repository.getAttachmentsForNote(noteId);

      expect(updatedNote, isNotNull);
      expect(
        updatedNote!.originalText,
        'Start here\n\nAnd continue here',
      );
      expect(attachments, hasLength(2));
    });

    test('watchNotesByIds returns only the requested active notes', () async {
      final firstId = await repository.addNote('First', 'one');
      final secondId = await repository.addNote(
        'Second',
        'two',
        trashedAt: DateTime.utc(2026, 5, 11, 12),
      );
      final thirdId = await repository.addNote('Third', 'three');

      final notes = await repository.watchNotesByIds(<int>[
        firstId,
        secondId,
        thirdId,
      ]).first;

      expect(notes.map((note) => note.id), <int>[thirdId, firstId]);
    });

    test('watchInboxActivityNotes only returns visible AI activity notes',
        () async {
      await repository.addNote(
        'Processing',
        'active',
        aiStatus: AiNoteStatus.processing,
      );
      await repository.addNote(
        'Queued',
        'pending',
        aiStatus: AiNoteStatus.queued,
      );
      await repository.addNote(
        'Succeeded',
        'done',
        aiStatus: AiNoteStatus.succeeded,
      );
      await repository.addNote(
        'Trashed',
        'hidden',
        aiStatus: AiNoteStatus.failed,
        trashedAt: DateTime.utc(2026, 5, 11, 12),
      );

      final notes = await repository.watchInboxActivityNotes().first;

      expect(notes.map((note) => note.title), <String>['Queued', 'Processing']);
    });

    test(
      'permanentlyDeleteNote preserves applied tasks and routines but clears note links',
      () async {
        final noteId = await repository.addNote(
          'Linked note',
          'Buy milk and stretch',
          aiStatus: AiNoteStatus.succeeded,
        );
        final tasksRepository = TasksRepository(db);
        final routinesRepository = RoutinesRepository(db);
        final taskId = await tasksRepository.addTask(
          sourceNoteId: noteId,
          title: 'Buy milk',
        );
        final routineId = await routinesRepository.addRoutine(
          sourceNoteId: noteId,
          title: 'Stretch',
        );
        await db.into(db.routineLogs).insert(
              RoutineLogsCompanion.insert(
                routineItemId: routineId,
                dayKey: '2026-05-05',
              ),
            );
        await db.into(db.eventSuggestions).insert(
              EventSuggestionsCompanion.insert(
                sourceNoteId: noteId,
                title: 'Milk run',
              ),
            );
        await db.into(db.aiJobs).insert(
              AiJobsCompanion.insert(
                noteId: noteId,
                noteRevision: 1,
              ),
            );
        await db.into(db.aiSuggestions).insert(
              AiSuggestionsCompanion.insert(
                sourceNoteId: noteId,
                noteRevision: 1,
                kind: 'task',
                title: 'Buy milk',
                status: const Value('pending'),
              ),
            );

        final deleted = await repository.permanentlyDeleteNote(
          noteId,
          deleteFiles: false,
        );

        expect(deleted, 1);
        expect(await repository.getNoteById(noteId), isNull);

        final task = await (db.select(
          db.tasks,
        )..where((t) => t.id.equals(taskId)))
            .getSingle();
        final routine = await (db.select(
          db.routineItems,
        )..where((t) => t.id.equals(routineId)))
            .getSingle();
        final routineLogs = await (db.select(
          db.routineLogs,
        )..where((t) => t.routineItemId.equals(routineId)))
            .get();
        final eventSuggestions = await (db.select(
          db.eventSuggestions,
        )..where((t) => t.sourceNoteId.equals(noteId)))
            .get();
        final aiJobs = await (db.select(
          db.aiJobs,
        )..where((t) => t.noteId.equals(noteId)))
            .get();
        final aiSuggestions = await (db.select(
          db.aiSuggestions,
        )..where((t) => t.sourceNoteId.equals(noteId)))
            .get();

        expect(task.sourceNoteId, isNull);
        expect(routine.sourceNoteId, isNull);
        expect(routineLogs, hasLength(1));
        expect(eventSuggestions, isEmpty);
        expect(aiJobs, isEmpty);
        expect(aiSuggestions, isEmpty);
      },
    );
  });
}
