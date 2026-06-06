import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/services/backup_service.dart';

void main() {
  group('BackupService', () {
    late AppDatabase db;
    late NotesRepository notesRepository;
    late TasksRepository tasksRepository;
    late RoutinesRepository routinesRepository;
    late BackupService backupService;
    late Directory tempRoot;
    late Directory backupsDirectory;
    late Directory attachmentsDirectory;
    late Directory exportsDirectory;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      tempRoot = await Directory.systemTemp.createTemp('mindflow-backup-test');
      backupsDirectory = Directory('${tempRoot.path}${Platform.pathSeparator}backups');
      attachmentsDirectory = Directory(
        '${tempRoot.path}${Platform.pathSeparator}attachments',
      );
      exportsDirectory = Directory(
        '${tempRoot.path}${Platform.pathSeparator}exports',
      );
      notesRepository = NotesRepository(
        db,
        attachmentsDirectoryResolver: () async => attachmentsDirectory,
      );
      tasksRepository = TasksRepository(db);
      routinesRepository = RoutinesRepository(db);
      backupService = BackupService(
        db: db,
        notesRepository: notesRepository,
        backupsDirectoryResolver: () async => backupsDirectory,
        attachmentsDirectoryResolver: () async => attachmentsDirectory,
        exportsDirectoryResolver: () async => exportsDirectory,
      );
    });

    tearDown(() async {
      await db.close();
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('creates and restores a full local zip backup', () async {
      final sourceAttachment = File(
        '${tempRoot.path}${Platform.pathSeparator}source.txt',
      );
      await sourceAttachment.writeAsString('attachment-body');

      final noteId = await notesRepository.addNote(
        'Backup note',
        'Original note body',
        refinedText: 'Refined note body',
        tags: 'Work,Home',
        aiStatus: 'succeeded',
        aiRevision: 2,
        isPinned: true,
        colorIndex: 4,
        attachmentSourcePaths: [sourceAttachment.path],
      );

      final routineId = await routinesRepository.addRoutine(
        sourceNoteId: noteId,
        title: 'Morning walk',
        details: '15 minutes',
        repeatPattern: 'weekdays',
        repeatDaysCsv: '1,2,3,4,5',
        reminderMinutes: 7 * 60 + 30,
      );
      await (db.update(db.routineItems)..where((t) => t.id.equals(routineId)))
          .write(
        RoutineItemsCompanion(trashedAt: Value(DateTime.utc(2026, 6, 1, 10))),
      );

      await tasksRepository.addTask(
        sourceNoteId: noteId,
        title: 'Follow up',
        details: 'Send the email',
        category: 'Work',
        dueAt: DateTime(2026, 3, 24, 15, 0),
        reminderAt: DateTime(2026, 3, 24, 14, 0),
      );
      await (db.update(db.tasks)..where((t) => t.title.equals('Follow up'))).write(
        TasksCompanion(trashedAt: Value(DateTime.utc(2026, 6, 1, 9))),
      );

      final jobId = await db.into(db.aiJobs).insert(
            AiJobsCompanion.insert(
              noteId: noteId,
              noteRevision: 2,
              status: const Value('succeeded'),
              notifiedAt: Value(DateTime.now()),
            ),
          );
      await db.into(db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              sourceNoteId: noteId,
              noteRevision: 2,
              kind: 'task',
              title: 'Follow up',
              status: const Value('pending'),
              category: const Value('Work'),
              trashedAt: Value(DateTime.utc(2026, 6, 1, 11)),
              trashedWithSourceNote: const Value(false),
            ),
          );
      await db.into(db.routineLogs).insert(
            RoutineLogsCompanion.insert(
              routineItemId: routineId,
              dayKey: '2026-03-24',
              completed: const Value(true),
            ),
          );

      final backup = await backupService.createBackup();
      expect(File(backup.filePath).existsSync(), isTrue);

      await notesRepository.addNote('Temporary note', 'throwaway');
      await db.delete(db.aiJobs).go();

      final restore = await backupService.restoreBackup(backup.filePath);

      final restoredNotes = await db.select(db.notes).get();
      final restoredTasks = await db.select(db.tasks).get();
      final restoredRoutines = await db.select(db.routineItems).get();
      final restoredSuggestions = await db.select(db.aiSuggestions).get();
      final restoredJobs = await db.select(db.aiJobs).get();
      final restoredAttachments = await db.select(db.noteAttachments).get();

      expect(restore.notes, 1);
      expect(restore.tasks, 1);
      expect(restore.routines, 1);
      expect(restore.aiSuggestions, 1);
      expect(restoredNotes, hasLength(1));
      expect(restoredTasks, hasLength(1));
      expect(restoredRoutines, hasLength(1));
      expect(restoredSuggestions, hasLength(1));
      expect(restoredJobs.single.id, jobId);
      expect(restoredTasks.single.reminderAt, DateTime(2026, 3, 24, 14, 0));
      expect(
        restoredTasks.single.trashedAt!.isAtSameMomentAs(
          DateTime.utc(2026, 6, 1, 9),
        ),
        isTrue,
      );
      expect(restoredRoutines.single.reminderMinutes, 7 * 60 + 30);
      expect(
        restoredRoutines.single.trashedAt!.isAtSameMomentAs(
          DateTime.utc(2026, 6, 1, 10),
        ),
        isTrue,
      );
      expect(
        restoredSuggestions.single.trashedAt!.isAtSameMomentAs(
          DateTime.utc(2026, 6, 1, 11),
        ),
        isTrue,
      );
      expect(restoredSuggestions.single.trashedWithSourceNote, isFalse);
      expect(restoredAttachments, hasLength(1));
      expect(File(restoredAttachments.single.filePath).existsSync(), isTrue);
      expect(
        await File(restoredAttachments.single.filePath).readAsString(),
        'attachment-body',
      );
    });

    test('imports note text and lightweight JSON without full restore', () async {
      final textImport = await backupService.importNotesFromTextOrJson(
        'Simple imported text',
      );
      final jsonImport = await backupService.importNotesFromTextOrJson(
        '{"title":"JSON import","text":"Structured body","labels":["Work"]}',
      );

      final notes = await db.select(db.notes).get();
      final labels = await db.select(db.labels).get();

      expect(textImport.importedCount, 1);
      expect(jsonImport.importedCount, 1);
      expect(notes, hasLength(2));
      expect(notes.first.originalText, 'Simple imported text');
      expect(notes.last.title, 'JSON import');
      expect(notes.last.originalText, 'Structured body');
      expect(labels.map((item) => item.name), contains('Work'));
    });

    test('lists and imports local exported note files', () async {
      await exportsDirectory.create(recursive: true);
      final textFile = File(
        '${exportsDirectory.path}${Platform.pathSeparator}meeting.txt',
      );
      final jsonFile = File(
        '${exportsDirectory.path}${Platform.pathSeparator}shopping.json',
      );
      final ignoredFile = File(
        '${exportsDirectory.path}${Platform.pathSeparator}photo.png',
      );

      await textFile.writeAsString('Meeting at 10, call Diana.');
      await jsonFile.writeAsString(
        '{"title":"Shopping","text":"Buy milk","labels":["Home"]}',
      );
      await ignoredFile.writeAsBytes(<int>[1, 2, 3]);

      final exports = await backupService.listExportedNotes();

      expect(exports.map((item) => item.fileName), containsAll(<String>[
        'meeting.txt',
        'shopping.json',
      ]));
      expect(exports.map((item) => item.fileName), isNot(contains('photo.png')));

      final importedText = await backupService.importNotesFromExportFile(
        textFile.path,
      );
      final importedJson = await backupService.importNotesFromExportFile(
        jsonFile.path,
      );

      final notes = await db.select(db.notes).get();
      final labels = await db.select(db.labels).get();

      expect(importedText.importedCount, 1);
      expect(importedJson.importedCount, 1);
      expect(notes, hasLength(2));
      expect(notes.first.originalText, 'Meeting at 10, call Diana.');
      expect(notes.last.title, 'Shopping');
      expect(notes.last.originalText, 'Buy milk');
      expect(labels.map((item) => item.name), contains('Home'));
    });

    test('tracks pending suggestion counts and notification timestamps', () async {
      final noteId = await notesRepository.addNote('AI note', 'Body');
      final aiRepository = AiRepository(db);
      final jobId = await db.into(db.aiJobs).insert(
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
              title: 'Pending item',
            ),
          );

      expect(
        await aiRepository.pendingSuggestionCountForNoteRevision(
          noteId: noteId,
          noteRevision: 1,
        ),
        1,
      );

      await aiRepository.markJobNotified(jobId);
      final job = await aiRepository.getJobById(jobId);
      expect(job?.notifiedAt, isNotNull);
    });
  });
}
