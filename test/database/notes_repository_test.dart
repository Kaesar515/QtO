import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/note_list_query.dart';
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

    test('watchVisibleNoteRows returns lightweight modified-order rows',
        () async {
      final alphaId = await repository.addNote(
        'Alpha',
        'body',
        refinedText: 'Alpha refined',
        tags: 'Work,Urgent',
        aiStatus: AiNoteStatus.processing,
        colorIndex: 3,
        isChecklist: true,
        manualOrder: 5,
        updatedAt: DateTime.utc(2026, 5, 14, 10),
      );
      final pinnedId = await repository.addNote(
        'Pinned',
        'body',
        isPinned: true,
        manualOrder: 99,
        updatedAt: DateTime.utc(2026, 5, 14, 8),
      );
      final betaId = await repository.addNote(
        'Beta',
        'body',
        manualOrder: 1,
        updatedAt: DateTime.utc(2026, 5, 14, 12),
      );

      final rows = await repository
          .watchVisibleNoteRows(
            query: const NotesListQuery(
              sortMode: NotesSortMode.modified,
              pageSize: 10,
            ),
          )
          .first;

      expect(rows.map((row) => row.id), <int>[pinnedId, betaId, alphaId]);
      expect(
        rows.map((row) => row.isPinned),
        <bool>[true, false, false],
      );
      expect(
        rows.firstWhere((row) => row.id == betaId).manualOrder,
        1,
      );
      expect(
        rows.firstWhere((row) => row.id == alphaId).updatedAt.toUtc(),
        DateTime.utc(2026, 5, 14, 10),
      );
      final alphaRow = rows.firstWhere((row) => row.id == alphaId);
      expect(alphaRow.title, 'Alpha');
      expect(alphaRow.originalText, 'body');
      expect(alphaRow.refinedText, 'Alpha refined');
      expect(
        alphaRow.tags?.split(',').map((tag) => tag.trim()).toSet(),
        <String>{'Work', 'Urgent'},
      );
      expect(alphaRow.aiStatus, AiNoteStatus.processing);
      expect(alphaRow.colorIndex, 3);
      expect(alphaRow.isChecklist, isTrue);
    });

    test('watchVisibleNoteRows filters search and label matches', () async {
      await repository.addNote(
        'Alpha entry',
        'find me',
        tags: 'Work,Deep',
      );
      await repository.addNote(
        'Beta entry',
        'do not show',
        tags: 'Home',
      );

      final rows = await repository
          .watchVisibleNoteRows(
            query: const NotesListQuery(
              sortMode: NotesSortMode.modified,
              searchQuery: 'find',
              selectedLabel: 'work',
              pageSize: 10,
            ),
          )
          .first;

      expect(rows, hasLength(1));
      expect(rows.single.isPinned, isFalse);
    });

    test('watchVisibleNoteRows escapes SQL like wildcards in search', () async {
      final exactId = await repository.addNote(
        'Budget 100% ready',
        r'path_with_underscore',
      );
      await repository.addNote(
        'Budget 1000 ready',
        'pathXwithXunderscore',
      );

      final rows = await repository
          .watchVisibleNoteRows(
            query: const NotesListQuery(
              sortMode: NotesSortMode.modified,
              searchQuery: r'100% ready',
              pageSize: 10,
            ),
          )
          .first;

      expect(rows.map((row) => row.id), <int>[exactId]);
    });

    test('getActiveSourceOrderIdsForReorder preserves source ordering',
        () async {
      final unpinnedOldId = await repository.addNote(
        'Unpinned old',
        'body',
        tags: 'Work',
        manualOrder: 2,
        updatedAt: DateTime.utc(2026, 5, 14, 8),
      );
      final pinnedId = await repository.addNote(
        'Pinned',
        'body',
        isPinned: true,
        tags: 'Work',
        manualOrder: 4,
        updatedAt: DateTime.utc(2026, 5, 14, 7),
      );
      final unpinnedNewId = await repository.addNote(
        'Unpinned new',
        'body',
        tags: 'Work',
        manualOrder: 2,
        updatedAt: DateTime.utc(2026, 5, 14, 11),
      );
      await repository.addNote(
        'Filtered home',
        'body',
        tags: 'Home',
        manualOrder: 0,
      );

      final ids = await repository.getActiveSourceOrderIdsForReorder(
        selectedLabel: 'work',
      );

      expect(ids, <int>[pinnedId, unpinnedNewId, unpinnedOldId]);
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

    test('moveToTrash keeps pending suggestions in trash with the note',
        () async {
      final noteId = await repository.addNote(
        'Linked note',
        'Buy milk and stretch',
        aiStatus: AiNoteStatus.succeeded,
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

      await repository.moveToTrash(noteId);

      final note = await repository.getNoteById(noteId);
      final suggestions = await (db.select(db.aiSuggestions)
            ..where((t) => t.sourceNoteId.equals(noteId)))
          .get();

      expect(note, isNotNull);
      expect(note!.trashedAt, isNotNull);
      expect(suggestions, hasLength(1));
      expect(suggestions.single.status, 'pending');
      expect(suggestions.single.trashedAt, isNotNull);
      expect(suggestions.single.trashedWithSourceNote, isTrue);
    });

    test('restoreFromTrash restores note-owned pending suggestions', () async {
      final noteId = await repository.addNote(
        'Linked note',
        'Buy milk and stretch',
        aiStatus: AiNoteStatus.succeeded,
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
      await repository.moveToTrash(noteId);

      final trashedNote = await repository.getNoteById(noteId);
      await repository.restoreFromTrash(noteId);

      final restoredNote = await repository.getNoteById(noteId);
      final suggestions = await (db.select(db.aiSuggestions)
            ..where((t) => t.sourceNoteId.equals(noteId)))
          .get();

      expect(restoredNote, isNotNull);
      expect(restoredNote!.trashedAt, isNull);
      expect(suggestions, hasLength(1));
      expect(suggestions.single.status, 'pending');
      expect(suggestions.single.trashedAt, isNull);
      expect(suggestions.single.trashedWithSourceNote, isFalse);
      expect(suggestions.single.noteRevision, trashedNote!.aiRevision);
    });
  });
}
