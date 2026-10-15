import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ui/screens/stats_screen.dart';
import 'package:mind_flow/database/ai_chat_repository.dart';
import 'package:mind_flow/ai/domain/entities/ai_chat_message_role.dart';
import 'package:mind_flow/domain/routine_schedule.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/stats_repository.dart';
import 'package:mind_flow/database/note_editor_state.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/services/backup_service.dart';

void main() {
  late AppDatabase db;
  late NotesRepository notes;
  late TasksRepository tasks;
  late RoutinesRepository routines;
  late BackupService backups;
  late Directory root, attachments;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    root = await Directory.systemTemp.createTemp('qto-synthetic-review-');
    attachments = Directory('${root.path}/attachments');
    notes = NotesRepository(db,
        attachmentsDirectoryResolver: () async => attachments);
    tasks = TasksRepository(db);
    routines = RoutinesRepository(db);
    backups = BackupService(
        db: db,
        notesRepository: notes,
        backupsDirectoryResolver: () async => Directory('${root.path}/backups'),
        attachmentsDirectoryResolver: () async => attachments,
        exportsDirectoryResolver: () async =>
            Directory('${root.path}/exports'));
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });
  Future<File> malformed(Map<String, dynamic> payload) async {
    final archive = Archive()
      ..addFile(ArchiveFile.string(
          'manifest.json', jsonEncode({'format': BackupService.backupFormat})))
      ..addFile(ArchiveFile.string('payload.json', jsonEncode(payload)));
    final f = File('${root.path}/malformed.zip');
    return f.writeAsBytes(ZipEncoder().encode(archive)!);
  }

  test('regression: failed restore preserves current attachment', () async {
    final source =
        await File('${root.path}/photo.jpg').writeAsString('SYNTHETIC PHOTO');
    final id = await notes.addNote('Keep me', 'SYNTHETIC NOTE',
        attachmentSourcePaths: [source.path]);
    final before = (await notes.getAttachmentsForNote(id)).single;
    final bad = await malformed({
      'notes': [
        {'id': 42, 'title': 17, 'originalText': 'bad'}
      ]
    });
    await expectLater(backups.restoreBackup(bad.path), throwsA(anything));
    expect(await notes.getNoteById(id), isNotNull);
    expect(await notes.getAttachmentsForNote(id), hasLength(1));
    expect(await File(before.filePath).exists(), isTrue);
  });
  test('regression: format-only payload is rejected without erasing notes',
      () async {
    await notes.addNote('Keep me', 'SYNTHETIC NOTE');
    final bad = await malformed({});
    await expectLater(backups.restoreBackup(bad.path), throwsFormatException);
    expect(await db.select(db.notes).get(), hasLength(1));
  });
  test('regression: editor state restores to backup value', () async {
    final id = await notes.addNote('Style', 'SYNTHETIC NOTE');
    const large = NoteEditorStateRecord(
        original: NoteEditorTextState(bodySize: NoteBodySize.large),
        refined: NoteEditorTextState());
    await notes.saveNoteEditorState(noteId: id, state: large);
    final backup = await backups.createBackup();
    await notes.saveNoteEditorState(
        noteId: id, state: NoteEditorStateRecord.empty);
    await backups.restoreBackup(backup.filePath);
    expect((await notes.loadNoteEditorState(id)).original.bodySize,
        NoteBodySize.large);
  });
  test('regression: midnight task belongs only to the correct date', () async {
    await tasks.addTask(
        title: 'Midnight',
        dueAt: DateTime(2026, 10, 15),
        placement: TaskPlacement.scheduled);
    expect(await tasks.watchTasksByDate(DateTime(2026, 10, 14)).first, isEmpty);
    expect(await tasks.watchTasksByDate(DateTime(2026, 10, 15)).first,
        hasLength(1));
  });
  test('regression: trashed entities do not count in statistics', () async {
    final nid = await notes.addNote('Trash', 'SYNTHETIC');
    await notes.moveToTrash(nid);
    final tid = await tasks.addTask(
        title: 'Trash', dueAt: DateTime.now(), status: 'completed');
    await tasks.moveTaskToTrash(tid);
    final stats = StatsRepository(db);
    expect(await stats.totalNotesCount(), 0);
    expect(await stats.totalTasksCompleted(), 0);
  });
  test('regression: overlapping completions keep one routine day row',
      () async {
    final id = await routines.addRoutine(title: 'Routine');
    await Future.wait(List.generate(
        2, (_) => routines.toggleRoutineCompletion(id, DateTime.now(), true)));
    expect(await db.select(db.routineLogs).get(), hasLength(1));
    await routines.toggleRoutineCompletion(id, DateTime.now(), false);
    expect((await db.select(db.routineLogs).get()).single.completed, false);
  });
  test('regression: automatic routine purge removes child logs', () async {
    final id = await routines.addRoutine(title: 'Routine');
    await routines.toggleRoutineCompletion(id, DateTime.now(), true);
    await routines.moveRoutineToTrash(id, now: DateTime(2020));
    expect(await routines.purgeTrashedRoutinesBefore(DateTime(2021)), 1);
    expect(await db.select(db.routineLogs).get(), isEmpty);
  });
  test('regression: permanent note deletion removes attachment rows', () async {
    final source =
        await File('${root.path}/photo.jpg').writeAsString('SYNTHETIC PHOTO');
    final id = await notes
        .addNote('Delete', 'SYNTHETIC', attachmentSourcePaths: [source.path]);
    await notes.permanentlyDeleteNote(id);
    expect(await db.select(db.notes).get(), isEmpty);
    expect(await db.select(db.noteAttachments).get(), isEmpty);
  });
  test('regression: retained statistics provider refreshes after mutations',
      () async {
    final container =
        ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    final subscription = container.listen(statsDashboardProvider, (_, __) {});
    final initial = await container.read(statsDashboardProvider.future);
    expect(initial.totalNotes, 0);
    await notes.addNote('New', 'SYNTHETIC');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect((await container.read(statsDashboardProvider.future)).totalNotes, 1);
    expect(await StatsRepository(db).totalNotesCount(), 1);
    subscription.close();
    container.dispose();
  });
  test('regression: missing attachment restore is rejected', () async {
    final bad = await malformed({
      'notes': [
        {'id': 1, 'title': 'Image', 'originalText': ''}
      ],
      'noteAttachments': [
        {'id': 1, 'noteId': 1, 'backupPath': 'attachments/missing.jpg'}
      ]
    });
    await expectLater(backups.restoreBackup(bad.path), throwsFormatException);
    expect(await db.select(db.noteAttachments).get(), isEmpty);
  });
  test('regression: chat image bytes round trip in full backup', () async {
    final image = await File('${root.path}/cache-camera.jpg')
        .writeAsString('SYNTHETIC IMAGE');
    final chats = AiChatRepository(db);
    final cid = await chats.createConversation();
    await chats.addMessage(
        conversationId: cid,
        role: AiChatMessageRole.user,
        text: 'Photo',
        attachmentPath: image.path);
    final backup = await backups.createBackup();
    await image.delete();
    await backups.restoreBackup(backup.filePath);
    final restored = (await chats.getMessages(cid)).single;
    expect(restored.attachmentPath, isNot(image.path));
    expect(
        await File(restored.attachmentPath!).readAsString(), "SYNTHETIC IMAGE");
  });
  test('regression: Berlin DST windows visit each calendar date once',
      () async {
    final start = DateTime(2026, 10, 24), end = DateTime(2026, 10, 26);
    final id = await routines.addRoutine(title: 'Daily');
    await (db.update(db.routineItems)..where((t) => t.id.equals(id)))
        .write(RoutineItemsCompanion(createdAt: Value(DateTime(2026, 1, 1))));
    if (start.timeZoneOffset == end.timeZoneOffset) {
      markTestSkipped('Host zone does not cover Berlin DST');
      return;
    }
    final routine = (await routines.getRoutineById(id))!;
    expect(
        countRoutineCompletedScheduledDays(routine, {'2026-10-25'}, start, end),
        1);
    expect(
        countRoutineCompletedScheduledDays(routine, {'2026-10-26'}, start, end),
        1);
    expect(
        countRoutineScheduledDays(
            routine, DateTime(2026, 3, 28), DateTime(2026, 3, 30)),
        3);
  });

  test('regression: editor title save preserves completed AI result', () async {
    final id = await notes.addNote('Draft', 'SYNTHETIC ORIGINAL',
        aiStatus: 'processing', aiRevision: 1);
    final captured = (await notes.getNoteById(id))!;
    await (db.update(db.notes)..where((t) => t.id.equals(id))).write(
        const NotesCompanion(
            refinedText: Value('SYNTHETIC AI RESULT'),
            aiStatus: Value('succeeded'),
            aiRevision: Value(2)));
    await notes.saveEditorChanges(
        baseline: captured,
        edited: captured.copyWith(title: 'Edited title'),
        aiInputChanged: false);
    final after = (await notes.getNoteById(id))!;
    expect(after.refinedText, 'SYNTHETIC AI RESULT');
    expect(after.aiStatus, 'succeeded');
    expect(after.aiRevision, 2);
  });

  test('regression: interrupted chat is recovered after reopen', () async {
    final dbFile = File('${root.path}/restart.sqlite');
    var persistent = AppDatabase.forTesting(NativeDatabase(dbFile));
    final cid = await AiChatRepository(persistent).createConversation();
    final pendingId = await AiChatRepository(persistent)
        .startUserTurn(conversationId: cid, userText: 'SYNTHETIC FIRST');
    await AiChatRepository(persistent).updateAssistantMessageProgress(
        messageId: pendingId, text: 'Partial reply');
    await persistent.close();
    persistent = AppDatabase.forTesting(NativeDatabase(dbFile));
    try {
      final restarted = AiChatRepository(persistent);
      await restarted.recoverInterruptedReplies();
      expect(await restarted.hasPendingAssistantMessage(cid), false);
      expect((await restarted.getMessages(cid)).last.content, 'Partial reply');
      await restarted.startUserTurn(
          conversationId: cid, userText: 'SYNTHETIC NEXT');
    } finally {
      await persistent.close();
    }
  });
  test('regression: append preserves existing refined manual additions',
      () async {
    final id = await notes.addNote('Note', 'SYNTHETIC RAW',
        refinedText: 'SYNTHETIC POLISHED WITH USER ADDITIONS',
        aiStatus: 'succeeded');
    await notes.appendTextToNote(
        noteId: id, text: 'SYNTHETIC APPEND', storeAsFinalContent: true);
    final after = (await notes.getNoteById(id))!;
    expect(after.originalText, 'SYNTHETIC RAW\n\nSYNTHETIC APPEND');
    expect(after.refinedText,
        'SYNTHETIC POLISHED WITH USER ADDITIONS\n\nSYNTHETIC APPEND');
  });

  Future<File> rewriteBackup(void Function(Map<String, dynamic>) mutate,
      {bool omitImages = false}) async {
    final backup = await backups.createBackup();
    final decoded =
        ZipDecoder().decodeBytes(await File(backup.filePath).readAsBytes());
    final payload = jsonDecode(
            utf8.decode(decoded.findFile('payload.json')!.content as List<int>))
        as Map<String, dynamic>;
    mutate(payload);
    final archive = Archive();
    for (final entry in decoded.files) {
      if (entry.name == 'payload.json') continue;
      if (omitImages && entry.name.startsWith('attachments/')) continue;
      archive.addFile(entry);
    }
    archive.addFile(ArchiveFile.string('payload.json', jsonEncode(payload)));
    return File('${root.path}/rewritten.zip')
        .writeAsBytes(ZipEncoder().encode(archive)!);
  }

  test('restore insertion failure keeps original database and image bytes',
      () async {
    final image =
        await File('${root.path}/photo.jpg').writeAsString('keep image');
    final id = await notes
        .addNote('Keep', 'Keep body', attachmentSourcePaths: [image.path]);
    final originalPath =
        (await notes.getAttachmentsForNote(id)).single.filePath;
    final chats = AiChatRepository(db);
    final cid = await chats.createConversation();
    await chats.addMessage(conversationId: cid, role: AiChatMessageRole.user, text: 'Synthetic');
    final invalid = await rewriteBackup((_) {});
    await db.customStatement("CREATE TRIGGER restore_failure BEFORE INSERT ON ai_chat_messages BEGIN SELECT RAISE(ABORT, 'synthetic restore write failure'); END");
    await expectLater(backups.restoreBackup(invalid.path), throwsA(anything));
    expect((await notes.getNoteById(id))!.originalText, 'Keep body');
    expect(await File(originalPath).readAsString(), 'keep image');
    expect(
        await attachments
            .list()
            .where((entry) => entry.path.contains('restore-'))
            .length,
        0);
  });

  test('full schema backup with missing photo rejects before replacing data',
      () async {
    final image =
        await File('${root.path}/photo.jpg').writeAsString('keep image');
    final id = await notes
        .addNote('Keep', 'Keep body', attachmentSourcePaths: [image.path]);
    final originalPath =
        (await notes.getAttachmentsForNote(id)).single.filePath;
    final invalid = await rewriteBackup((_) {}, omitImages: true);
    await expectLater(
        backups.restoreBackup(invalid.path), throwsFormatException);
    expect((await notes.getNoteById(id))!.title, 'Keep');
    expect(await File(originalPath).readAsString(), 'keep image');
  });

  test('legacy backup restores without stale editor state', () async {
    final id = await notes.addNote('Keep', 'body');
    const large = NoteEditorStateRecord(
        original: NoteEditorTextState(bodySize: NoteBodySize.large),
        refined: NoteEditorTextState());
    await notes.saveNoteEditorState(noteId: id, state: large);
    final old =
        await rewriteBackup((payload) => payload.remove('noteEditorStates'));
    await backups.restoreBackup(old.path);
    expect((await notes.loadNoteEditorState(id)).original.bodySize,
        NoteBodySize.normal);
  });

  test('sent chat photo survives deletion of picker cache', () async {
    final image = await File('${root.path}/cache.jpg').writeAsString('image');
    final chats = AiChatRepository(db,
        attachmentsDirectoryResolver: () async =>
            Directory('${root.path}/chat-media'));
    final cid = await chats.createConversation();
    await chats.startUserTurn(
        conversationId: cid, userText: 'Photo', attachmentPath: image.path);
    await image.delete();
    final user = (await chats.getMessages(cid)).first;
    expect(user.attachmentPath, isNot(image.path));
    expect(await File(user.attachmentPath!).readAsString(), 'image');
  });

  test(
      'permanent note deletion removes custom editor state with foreign keys off',
      () async {
    final id = await notes.addNote('Keep', 'body');
    await notes.saveNoteEditorState(
        noteId: id, state: NoteEditorStateRecord.empty);
    await notes.permanentlyDeleteNote(id);
    expect(await db.customSelect('SELECT * FROM note_editor_states').get(),
        isEmpty);
  });

  test('week task query excludes midnight at start of following week',
      () async {
    await tasks.addTask(
        title: 'Next week',
        dueAt: DateTime(2026, 10, 19),
        placement: TaskPlacement.scheduled);
    expect(await tasks.watchWeekTasks(DateTime(2026, 10, 14)).first, isEmpty);
  });

  test(
      'schema upgrade resolves duplicate routine days using last persisted state',
      () async {
    final file = File('${root.path}/migration.sqlite');
    var database = AppDatabase.forTesting(NativeDatabase(file));
    final routineId =
        await RoutinesRepository(database).addRoutine(title: 'Daily');
    await database.customStatement('DROP INDEX idx_routine_logs_day');
    await database.into(database.routineLogs).insert(
        RoutineLogsCompanion.insert(
            routineItemId: routineId,
            dayKey: '2026-10-04',
            completed: const Value(true)));
    await database.into(database.routineLogs).insert(
        RoutineLogsCompanion.insert(
            routineItemId: routineId,
            dayKey: '2026-10-04',
            completed: const Value(false)));
    await database.into(database.routineLogs).insert(RoutineLogsCompanion.insert(routineItemId: 999, dayKey: '2020-01-01'));
    await database.into(database.noteAttachments).insert(NoteAttachmentsCompanion.insert(noteId: 999, filePath: 'missing orphan photo'));
    await database.customStatement('INSERT INTO note_editor_states (note_id) VALUES (999)');
    await database.customStatement('PRAGMA user_version = 32');
    await database.close();
    database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final rows = await database.select(database.routineLogs).get();
      expect(rows, hasLength(1));
      expect(rows.single.completed, false);
      expect(await database.select(database.noteAttachments).get(), isEmpty);
      expect(await database.customSelect('SELECT * FROM note_editor_states').get(), isEmpty);
      await expectLater(
          database.into(database.routineLogs).insert(
              RoutineLogsCompanion.insert(
                  routineItemId: routineId, dayKey: '2026-10-04')),
          throwsA(anything));
    } finally {
      await database.close();
    }
  });
  test('title-only editor save preserves labels produced by late AI', () async {
    final id = await notes.addNote('Before', 'Original', tags: 'Home');
    final baseline = (await notes.getNoteById(id))!;
    await (db.update(db.notes)..where((t) => t.id.equals(id))).write(const NotesCompanion(tags: Value('Home, Work')));
    await notes.saveEditorChanges(baseline: baseline, edited: baseline.copyWith(title: 'After'), aiInputChanged: false);
    expect((await notes.getNoteById(id))!.tags, 'Home, Work');
  });

  test('new original input invalidates late refinement and queues the current revision', () async {
    final id = await notes.addNote('Draft', 'Old input', aiStatus: 'processing', aiRevision: 1);
    final baseline = (await notes.getNoteById(id))!;
    await (db.update(db.notes)..where((t) => t.id.equals(id))).write(const NotesCompanion(refinedText: Value('Old result'), aiStatus: Value('succeeded'), aiRevision: Value(2)));
    await notes.saveEditorChanges(baseline: baseline, edited: baseline.copyWith(originalText: 'New input', aiStatus: 'queued'), aiInputChanged: true, resetAiStatus: true);
    final after = (await notes.getNoteById(id))!;
    expect(after.originalText, 'New input'); expect(after.refinedText, isNull);
    expect(after.aiRevision, 3); expect(after.aiStatus, 'queued');
  });

  test('mismatched backup counts cannot erase existing notes', () async {
    final id = await notes.addNote('Keep', 'Body');
    final invalid = await rewriteBackup((payload) => (payload['notes'] as List).clear());
    await expectLater(backups.restoreBackup(invalid.path), throwsFormatException);
    expect(await notes.getNoteById(id), isNotNull);
  });

  test('legacy duplicate routine logs restore using last saved toggle', () async {
    final id = await routines.addRoutine(title: 'Daily');
    await routines.toggleRoutineCompletion(id, DateTime.now(), true);
    final old = await rewriteBackup((payload) {
      final rows = payload['routineLogs'] as List;
      rows.add({...rows.single as Map<String, dynamic>, 'id': 999, 'completed': false});
    });
    await backups.restoreBackup(old.path);
    final rows = await db.select(db.routineLogs).get();
    expect(rows, hasLength(1)); expect(rows.single.completed, false);
  });

  test('legacy chat path retained by restore is not removed by old-media cleanup', () async {
    final source = await File('${root.path}/photo.jpg').writeAsString('legacy image');
    final id = await notes.addNote('Photo', 'Body', attachmentSourcePaths: [source.path]);
    final originalPath = (await notes.getAttachmentsForNote(id)).single.filePath;
    final chats = AiChatRepository(db);
    final cid = await chats.createConversation();
    await chats.addMessage(conversationId: cid, role: AiChatMessageRole.user, text: 'Photo', attachmentPath: originalPath);
    final old = await rewriteBackup((payload) {
      final row = (payload['aiChatMessages'] as List).single as Map<String, dynamic>;
      row.remove('attachmentBackupPath'); row['attachmentPath'] = originalPath;
    });
    await backups.restoreBackup(old.path);
    final message = (await chats.getMessages(cid)).single;
    expect(await File(message.attachmentPath!).readAsString(), 'legacy image');
  });

  test('final append falls back to original when saved refined text is empty', () async {
    final id = await notes.addNote('Note', 'Original', refinedText: '');
    await notes.appendTextToNote(noteId: id, text: 'Append', storeAsFinalContent: true);
    final after = (await notes.getNoteById(id))!;
    expect(after.originalText, 'Original\n\nAppend');
    expect(after.refinedText, 'Original\n\nAppend');
  });

}
