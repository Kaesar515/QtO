import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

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
      final rows = await db.customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'note_attachments'",
      ).get();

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

    test('appendTextToNote can append attachments without losing text', () async {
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
  });
}
