import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final backupRefreshTickProvider = StateProvider<int>((ref) => 0);

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    db: ref.watch(databaseProvider),
    notesRepository: ref.watch(notesRepositoryProvider),
  );
});

final localBackupsProvider =
    FutureProvider.autoDispose<List<LocalBackupSummary>>(
  (ref) async {
    ref.watch(backupRefreshTickProvider);
    return ref.watch(backupServiceProvider).listBackups();
  },
);

final localExportedNotesProvider =
    FutureProvider.autoDispose<List<LocalExportedNoteSummary>>(
  (ref) async {
    ref.watch(backupRefreshTickProvider);
    return ref.watch(backupServiceProvider).listExportedNotes();
  },
);

class LocalBackupSummary {
  const LocalBackupSummary({
    required this.fileName,
    required this.filePath,
    required this.createdAt,
    required this.sizeBytes,
  });

  final String fileName;
  final String filePath;
  final DateTime createdAt;
  final int sizeBytes;
}

class LocalExportedNoteSummary {
  const LocalExportedNoteSummary({
    required this.fileName,
    required this.filePath,
    required this.modifiedAt,
    required this.sizeBytes,
  });

  final String fileName;
  final String filePath;
  final DateTime modifiedAt;
  final int sizeBytes;
}

class BackupOperationSummary {
  const BackupOperationSummary({
    required this.notes,
    required this.attachments,
    required this.tasks,
    required this.routines,
    required this.aiSuggestions,
  });

  final int notes;
  final int attachments;
  final int tasks;
  final int routines;
  final int aiSuggestions;
}

class NoteImportSummary {
  const NoteImportSummary({
    required this.importedCount,
  });

  final int importedCount;
}

class BackupService {
  BackupService({
    required AppDatabase db,
    required NotesRepository notesRepository,
    Future<Directory> Function()? backupsDirectoryResolver,
    Future<Directory> Function()? attachmentsDirectoryResolver,
    Future<Directory> Function()? exportsDirectoryResolver,
  })  : _db = db,
        _notesRepository = notesRepository,
        _backupsDirectoryResolver =
            backupsDirectoryResolver ?? _defaultBackupsDirectory,
        _attachmentsDirectoryResolver =
            attachmentsDirectoryResolver ?? _defaultAttachmentsDirectory,
        _exportsDirectoryResolver =
            exportsDirectoryResolver ?? _defaultExportsDirectory;

  static const backupFormat = 'mindflow-backup-v1';

  final AppDatabase _db;
  final NotesRepository _notesRepository;
  final Future<Directory> Function() _backupsDirectoryResolver;
  final Future<Directory> Function() _attachmentsDirectoryResolver;
  final Future<Directory> Function() _exportsDirectoryResolver;

  Future<List<LocalBackupSummary>> listBackups() async {
    final directory = await _backupsDirectory();
    if (!await directory.exists()) {
      return const <LocalBackupSummary>[];
    }

    final files = await directory
        .list()
        .where((entity) =>
            entity is File && entity.path.toLowerCase().endsWith('.zip'))
        .cast<File>()
        .toList();

    final summaries = <LocalBackupSummary>[];
    for (final file in files) {
      summaries.add(await _summaryForFile(file));
    }
    summaries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return summaries;
  }

  Future<List<LocalExportedNoteSummary>> listExportedNotes() async {
    final directory = await _exportsDirectory();
    if (!await directory.exists()) {
      return const <LocalExportedNoteSummary>[];
    }

    final files = await directory
        .list()
        .where((entity) =>
            entity is File && _isSupportedExportedNotePath(entity.path))
        .cast<File>()
        .toList();

    final summaries = <LocalExportedNoteSummary>[];
    for (final file in files) {
      final stat = await file.stat();
      summaries.add(
        LocalExportedNoteSummary(
          fileName: p.basename(file.path),
          filePath: file.path,
          modifiedAt: stat.modified,
          sizeBytes: stat.size,
        ),
      );
    }
    summaries.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return summaries;
  }

  Future<LocalBackupSummary> createBackup() async {
    final backupsDirectory = await _backupsDirectory();
    if (!await backupsDirectory.exists()) {
      await backupsDirectory.create(recursive: true);
    }

    final notes = await (_db.select(_db.notes)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final attachments = await (_db.select(_db.noteAttachments)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final tasks = await (_db.select(_db.tasks)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final routines = await (_db.select(_db.routineItems)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final routineLogs = await (_db.select(_db.routineLogs)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final eventSuggestions = await (_db.select(_db.eventSuggestions)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final aiJobs = await (_db.select(_db.aiJobs)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final aiSuggestions = await (_db.select(_db.aiSuggestions)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final labels = await (_db.select(_db.labels)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
    final pinnedLabels = await (_db.select(_db.pinnedLabels)
          ..orderBy([(t) => OrderingTerm.asc(t.label)]))
        .get();
    final conversations = await (_db.select(_db.aiChatConversations)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final messages = await (_db.select(_db.aiChatMessages)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final aiModels = await (_db.select(_db.aiModelLibrary)
          ..orderBy([(t) => OrderingTerm.asc(t.modelId)]))
        .get();
    final aiRuntimeProfiles = await (_db.select(_db.aiRuntimeProfiles)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final aiRuntimeSelections = await (_db.select(_db.aiRuntimeSelections)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final aiRuntimeEvents = await (_db.select(_db.aiRuntimeEvents)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();

    final attachmentPayload = <Map<String, dynamic>>[];
    final archive = Archive();

    for (final attachment in attachments) {
      final sourceFile = File(attachment.filePath);
      if (!await sourceFile.exists()) {
        throw const FormatException('A note attachment is unavailable.');
      }
      final backupPath =
          'attachments/note_${attachment.noteId}/attachment_${attachment.id}_${p.basename(attachment.filePath)}';
      attachmentPayload.add({
        'id': attachment.id,
        'noteId': attachment.noteId,
        'backupPath': backupPath,
        'createdAt': _encodeDateTime(attachment.createdAt),
      });
      archive.addFile(
        ArchiveFile(
          backupPath,
          await sourceFile.length(),
          await sourceFile.readAsBytes(),
        ),
      );
    }

    final messagePayload = <Map<String, dynamic>>[];
    for (final message in messages) {
      final row = _encodeMessage(message);
      final imagePath = message.attachmentPath;
      if (imagePath != null) {
        final image = File(imagePath);
        if (!await image.exists()) {
          throw const FormatException('A chat image is unavailable.');
        }
        final backupPath = 'chat-attachments/message_${message.id}_${p.basename(imagePath)}';
        archive.addFile(ArchiveFile(backupPath, await image.length(), await image.readAsBytes()));
        row['attachmentBackupPath'] = backupPath;
        row['attachmentPath'] = null;
      }
      messagePayload.add(row);
    }
    final editorStates = await _db.customSelect('SELECT * FROM note_editor_states').get();
    final payload = <String, dynamic>{
      'noteEditorStates': editorStates.map((row) => row.data).toList(),
      'notes': notes.map(_encodeNote).toList(growable: false),
      'noteAttachments': attachmentPayload,
      'tasks': tasks.map(_encodeTask).toList(growable: false),
      'routineItems': routines.map(_encodeRoutine).toList(growable: false),
      'routineLogs': routineLogs.map(_encodeRoutineLog).toList(growable: false),
      'eventSuggestions':
          eventSuggestions.map(_encodeEventSuggestion).toList(growable: false),
      'aiJobs': aiJobs.map(_encodeAiJob).toList(growable: false),
      'aiSuggestions':
          aiSuggestions.map(_encodeAiSuggestion).toList(growable: false),
      'labels': labels.map(_encodeLabel).toList(growable: false),
      'pinnedLabels':
          pinnedLabels.map(_encodePinnedLabel).toList(growable: false),
      'aiChatConversations':
          conversations.map(_encodeConversation).toList(growable: false),
      'aiChatMessages': messagePayload,
      'aiModelLibrary': aiModels.map(_encodeAiModel).toList(growable: false),
      'aiRuntimeProfiles': aiRuntimeProfiles
          .map(_encodeAiRuntimeProfile)
          .toList(growable: false),
      'aiRuntimeSelections': aiRuntimeSelections
          .map(_encodeAiRuntimeSelection)
          .toList(growable: false),
      'aiRuntimeEvents':
          aiRuntimeEvents.map(_encodeAiRuntimeEvent).toList(growable: false),
    };
    final manifest = <String, dynamic>{
      'format': backupFormat,
      'createdAt': DateTime.now().toIso8601String(),
      'counts': {
        'notes': notes.length,
        'attachments': attachmentPayload.length,
        'tasks': tasks.length,
        'routines': routines.length,
        'aiSuggestions': aiSuggestions.length,
      },
    };

    archive.addFile(
      ArchiveFile.string('manifest.json', jsonEncode(manifest)),
    );
    archive.addFile(
      ArchiveFile.string('payload.json', jsonEncode(payload)),
    );

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final outputFile = File(
      p.join(backupsDirectory.path, 'mindflow-backup-$timestamp.zip'),
    );
    final zipBytes = ZipEncoder().encode(archive);
    if (zipBytes == null) {
      throw StateError('Backup archive encoding failed.');
    }
    await outputFile.writeAsBytes(zipBytes, flush: true);
    return _summaryForFile(outputFile);
  }

  Future<BackupOperationSummary> restoreBackup(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw ArgumentError.value(filePath, 'filePath', 'Backup file not found.');
    }

    final decoded = ZipDecoder().decodeBytes(await file.readAsBytes());
    final manifestEntry = decoded.findFile('manifest.json');
    final payloadEntry = decoded.findFile('payload.json');
    if (manifestEntry == null || payloadEntry == null) {
      throw const FormatException(
          'Backup archive is missing manifest or payload.');
    }

    final manifest = jsonDecode(utf8.decode(manifestEntry.content as List<int>))
        as Map<String, dynamic>;
    if (manifest['format'] != backupFormat) {
      throw const FormatException('Unsupported backup format.');
    }

    final payload = jsonDecode(utf8.decode(payloadEntry.content as List<int>))
        as Map<String, dynamic>;

    _validatePayload(decoded, payload, manifest);
    final attachmentRoot = await _attachmentsDirectory();
    await attachmentRoot.create(recursive: true);
    // Immutable restore files make the database commit the only switch point.
    // A crash before commit leaves the live references and files untouched.
    final previousFiles = [
      ...(await _db.select(_db.noteAttachments).get()).map((row) => row.filePath),
      ...(await _db.select(_db.aiChatMessages).get()).map((row) => row.attachmentPath).whereType<String>(),
    ];
    final restoredDirectory = await attachmentRoot.createTemp('restore-');
    try {
      await _db.transaction(() async {
        await _clearDatabase();
        await _restorePayload(decoded, payload, restoredDirectory);
      });
    } catch (_) {
      await restoredDirectory.delete(recursive: true);
      rethrow;
    }

    final retainedPaths = {
      ...(await _db.select(_db.noteAttachments).get()).map((row) => p.normalize(row.filePath)),
      ...(await _db.select(_db.aiChatMessages).get()).map((row) => row.attachmentPath)
          .whereType<String>().map(p.normalize),
    };
    // Cleanup occurs only after commit. Interrupted cleanup cannot lose live data.
    for (final path in previousFiles.toSet()) {
      if (!p.isWithin(attachmentRoot.path, path) || p.isWithin(restoredDirectory.path, path) || retainedPaths.contains(p.normalize(path))) continue;
      try { final old = File(path); if (await old.exists()) await old.delete(); }
      on FileSystemException { /* A leftover file is safer than a failed restore. */ }
    }

    final notesCount = (payload['notes'] as List?)?.length ?? 0;
    final attachmentsCount = (payload['noteAttachments'] as List?)?.length ?? 0;
    final tasksCount = (payload['tasks'] as List?)?.length ?? 0;
    final routinesCount = (payload['routineItems'] as List?)?.length ?? 0;
    final aiSuggestionsCount = (payload['aiSuggestions'] as List?)?.length ?? 0;

    return BackupOperationSummary(
      notes: notesCount,
      attachments: attachmentsCount,
      tasks: tasksCount,
      routines: routinesCount,
      aiSuggestions: aiSuggestionsCount,
    );
  }

  Future<void> deleteBackup(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<NoteImportSummary> importNotesFromTextOrJson(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('No note content provided.');
    }

    final importedNotes = _parseImportedNotes(trimmed);
    for (final note in importedNotes) {
      await _notesRepository.addNote(
        note.title,
        note.originalText,
        refinedText: note.refinedText,
        tags: encodeStoredLabels(note.labels),
        colorIndex: note.colorIndex,
        isPinned: note.isPinned,
        isArchived: note.isArchived,
        storeAsFinalContent: true,
      );
    }
    return NoteImportSummary(importedCount: importedNotes.length);
  }

  Future<NoteImportSummary> importNotesFromExportFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw ArgumentError.value(filePath, 'filePath', 'Import file not found.');
    }
    if (!_isSupportedExportedNotePath(file.path)) {
      throw const FormatException('Unsupported exported note file.');
    }
    final content = await file.readAsString();
    return importNotesFromTextOrJson(content);
  }

  Future<Directory> _backupsDirectory() async {
    return _backupsDirectoryResolver();
  }

  Future<Directory> _attachmentsDirectory() async {
    return _attachmentsDirectoryResolver();
  }

  Future<Directory> _exportsDirectory() async {
    return _exportsDirectoryResolver();
  }

  Future<LocalBackupSummary> _summaryForFile(File file) async {
    final stat = await file.stat();
    return LocalBackupSummary(
      fileName: p.basename(file.path),
      filePath: file.path,
      createdAt: stat.modified,
      sizeBytes: stat.size,
    );
  }

  void _validatePayload(Archive archive, Map<String, dynamic> payload, Map<String, dynamic> manifest) {
    const collections = ['notes', 'noteAttachments', 'tasks', 'routineItems',
      'routineLogs', 'eventSuggestions', 'aiJobs', 'aiSuggestions', 'labels',
      'pinnedLabels', 'aiChatConversations', 'aiChatMessages', 'aiModelLibrary',
      'aiRuntimeProfiles', 'aiRuntimeSelections', 'aiRuntimeEvents'];
    for (final key in [...collections, if (payload.containsKey('noteEditorStates')) 'noteEditorStates']) {
      if (payload[key] is! List || (payload[key] as List).any((row) => row is! Map<String, dynamic>)) {
        throw const FormatException('Incomplete backup payload.');
      }
    }
    final ids = <String, Set<int>>{};
    for (final key in ['notes', 'noteAttachments', 'tasks', 'routineItems', 'routineLogs',
      'eventSuggestions', 'aiJobs', 'aiSuggestions', 'aiChatConversations', 'aiChatMessages',
      'aiRuntimeProfiles', 'aiRuntimeSelections', 'aiRuntimeEvents']) {
      final keys = <int>{};
      for (final row in payload[key] as List) {
        final id = row['id'];
        if (id is! int || !keys.add(id)) throw const FormatException('Invalid or duplicate backup row ID.');
      }
      ids[key] = keys;
    }
    final counts = manifest['counts'];
    if (counts != null) {
      if (counts is! Map) throw const FormatException('Invalid backup counts.');
      for (final entry in {'notes': 'notes', 'attachments': 'noteAttachments',
        'tasks': 'tasks', 'routines': 'routineItems', 'aiSuggestions': 'aiSuggestions'}.entries) {
        if (counts[entry.key] != (payload[entry.value] as List).length) {
          throw const FormatException('Backup counts do not match its data.');
        }
      }
    }
    void checkReferences(String collection, String field, String parent, {bool optional = false}) {
      for (final row in payload[collection] as List) {
        final id = row[field];
        if (optional && id == null) continue;
        if (!ids[parent]!.contains(id)) throw const FormatException('Invalid backup reference.');
      }
    }
    checkReferences('tasks', 'sourceNoteId', 'notes', optional: true);
    checkReferences('routineItems', 'sourceNoteId', 'notes', optional: true);
    checkReferences('routineLogs', 'routineItemId', 'routineItems');
    checkReferences('eventSuggestions', 'sourceNoteId', 'notes');
    checkReferences('aiJobs', 'noteId', 'notes');
    checkReferences('aiSuggestions', 'sourceNoteId', 'notes');
    checkReferences('aiChatMessages', 'conversationId', 'aiChatConversations');
    // Old backups may contain the duplicate day rows repaired by schema 33.
    final latestLogs = <String, Map<String, dynamic>>{};
    for (final row in (payload['routineLogs'] as List).cast<Map<String, dynamic>>()) {
      final key = '${row['routineItemId']}:${row['dayKey']}';
      final previous = latestLogs[key];
      if (previous == null || (row['id'] as int) > (previous['id'] as int)) latestLogs[key] = row;
    }
    payload['routineLogs'] = latestLogs.values.toList();
    final noteIds = ids['notes']!;
    for (final row in payload['noteAttachments'] as List) {
      final path = row['backupPath'];
      final file = path is String ? archive.findFile(path) : null;
      if (!noteIds.contains(row['noteId']) || file == null || !file.isFile) {
        throw const FormatException('Backup attachment is missing or invalid.');
      }
    }
    for (final row in payload['aiChatMessages'] as List) {
      final path = row['attachmentBackupPath'];
      if (path != null && (path is! String || archive.findFile(path)?.isFile != true)) {
        throw const FormatException('Backup chat image is missing.');
      }
    }
    for (final row in payload['noteEditorStates'] as List? ?? const []) {
      if (!noteIds.contains(row['note_id'])) {
        throw const FormatException('Invalid editor state reference.');
      }
    }
  }

  Future<void> _clearDatabase() async {
    await _db.customStatement('DELETE FROM note_editor_states');
    await _db.delete(_db.aiChatMessages).go();
    await _db.delete(_db.aiChatConversations).go();
    await _db.delete(_db.aiRuntimeEvents).go();
    await _db.delete(_db.aiRuntimeSelections).go();
    await _db.delete(_db.aiRuntimeProfiles).go();
    await _db.delete(_db.aiModelLibrary).go();
    await _db.delete(_db.aiSuggestions).go();
    await _db.delete(_db.aiJobs).go();
    await _db.delete(_db.eventSuggestions).go();
    await _db.delete(_db.noteAttachments).go();
    await _db.delete(_db.tasks).go();
    await _db.delete(_db.routineLogs).go();
    await _db.delete(_db.routineItems).go();
    await _db.delete(_db.pinnedLabels).go();
    await _db.delete(_db.labels).go();
    await _db.delete(_db.notes).go();
    await _db.customStatement('DELETE FROM sqlite_sequence');
  }

  Future<void> _restorePayload(
    Archive archive,
    Map<String, dynamic> payload,
    Directory attachmentDirectory,
  ) async {
    final noteRows = (payload['notes'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in noteRows) {
      await _db.into(_db.notes).insert(
            NotesCompanion.insert(
              id: Value(row['id'] as int),
              title: row['title'] as String,
              originalText: row['originalText'] as String,
              refinedText: Value(row['refinedText'] as String?),
              aiStatus: Value(row['aiStatus'] as String? ?? 'queued'),
              aiError: Value(row['aiError'] as String?),
              aiRevision: Value((row['aiRevision'] as num?)?.toInt() ?? 0),
              aiPrimaryKind: Value(row['aiPrimaryKind'] as String?),
              aiPrimaryCategory: Value(row['aiPrimaryCategory'] as String?),
              aiConfidence: Value((row['aiConfidence'] as num?)?.toDouble()),
              aiIntentClass: Value(row['aiIntentClass'] as String?),
              aiDecisionReason: Value(row['aiDecisionReason'] as String?),
              lastAiProcessedAt:
                  Value(_decodeDateTime(row['lastAiProcessedAt'])),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
              updatedAt:
                  Value(_decodeDateTime(row['updatedAt']) ?? DateTime.now()),
              tags: Value(row['tags'] as String?),
              manualOrder: Value((row['manualOrder'] as num?)?.toInt() ?? 0),
              isPinned: Value(row['isPinned'] as bool? ?? false),
              isArchived: Value(row['isArchived'] as bool? ?? false),
              trashedAt: Value(_decodeDateTime(row['trashedAt'])),
              colorIndex: Value((row['colorIndex'] as num?)?.toInt()),
              isChecklist: Value(row['isChecklist'] as bool? ?? false),
            ),
          );
    }

    for (final row in (payload['noteEditorStates'] as List? ?? const [])) {
      await _db.customStatement(
        'INSERT INTO note_editor_states (note_id, original_body_size, '
        'original_style_ranges_json, original_typing_style_json, refined_body_size, '
        'refined_style_ranges_json, refined_typing_style_json, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        [row['note_id'], row['original_body_size'], row['original_style_ranges_json'],
         row['original_typing_style_json'], row['refined_body_size'],
         row['refined_style_ranges_json'], row['refined_typing_style_json'], row['updated_at']],
      );
    }

    final labels = (payload['labels'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in labels) {
      await _db.into(_db.labels).insert(
            LabelsCompanion.insert(
              name: row['name'] as String,
              defaultColorIndex:
                  Value((row['defaultColorIndex'] as num?)?.toInt()),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
            ),
          );
    }

    final pinnedLabels = (payload['pinnedLabels'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in pinnedLabels) {
      await _db.into(_db.pinnedLabels).insert(
            PinnedLabelsCompanion.insert(
              label: row['label'] as String,
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
            ),
          );
    }

    final tasks = (payload['tasks'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in tasks) {
      await _db.into(_db.tasks).insert(
            TasksCompanion.insert(
              id: Value(row['id'] as int),
              sourceNoteId: Value((row['sourceNoteId'] as num?)?.toInt()),
              title: row['title'] as String,
              details: Value(row['details'] as String?),
              dueAt: Value(_decodeDateTime(row['dueAt'])),
              reminderAt: Value(_decodeDateTime(row['reminderAt'])),
              status: Value(row['status'] as String? ?? 'pending'),
              category: Value(row['category'] as String?),
              placement: Value(row['placement'] as String? ?? 'backlog'),
              priority: Value(row['priority'] as String? ?? 'important'),
              archivedAt: Value(_decodeDateTime(row['archivedAt'])),
              trashedAt: Value(_decodeDateTime(row['trashedAt'])),
              manualOrder: Value((row['manualOrder'] as num?)?.toInt() ?? 0),
            ),
          );
    }

    final routines = (payload['routineItems'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in routines) {
      await _db.into(_db.routineItems).insert(
            RoutineItemsCompanion.insert(
              id: Value(row['id'] as int),
              sourceNoteId: Value((row['sourceNoteId'] as num?)?.toInt()),
              title: row['title'] as String,
              details: Value(row['details'] as String?),
              repeatPattern: Value(row['repeatPattern'] as String? ?? 'daily'),
              repeatDaysCsv: Value(row['repeatDaysCsv'] as String?),
              reminderMinutes: Value((row['reminderMinutes'] as num?)?.toInt()),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
              manualOrder: Value((row['manualOrder'] as num?)?.toInt() ?? 0),
              archived: Value(row['archived'] as bool? ?? false),
              trashedAt: Value(_decodeDateTime(row['trashedAt'])),
            ),
          );
    }

    final routineLogs = (payload['routineLogs'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in routineLogs) {
      await _db.into(_db.routineLogs).insert(
            RoutineLogsCompanion.insert(
              id: Value(row['id'] as int),
              routineItemId: row['routineItemId'] as int,
              dayKey: row['dayKey'] as String,
              completed: Value(row['completed'] as bool? ?? false),
              completedAt: Value(_decodeDateTime(row['completedAt'])),
            ),
          );
    }

    final eventSuggestions =
        (payload['eventSuggestions'] as List? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    for (final row in eventSuggestions) {
      await _db.into(_db.eventSuggestions).insert(
            EventSuggestionsCompanion.insert(
              id: Value(row['id'] as int),
              sourceNoteId: row['sourceNoteId'] as int,
              title: row['title'] as String,
              startAt: Value(_decodeDateTime(row['startAt'])),
              endAt: Value(_decodeDateTime(row['endAt'])),
              confirmedToCalendar:
                  Value(row['confirmedToCalendar'] as bool? ?? false),
            ),
          );
    }

    final aiJobs = (payload['aiJobs'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in aiJobs) {
      await _db.into(_db.aiJobs).insert(
            AiJobsCompanion.insert(
              id: Value(row['id'] as int),
              noteId: row['noteId'] as int,
              noteRevision: row['noteRevision'] as int,
              status: Value(row['status'] as String? ?? 'queued'),
              startedAt:
                  Value(_decodeDateTime(row['startedAt']) ?? DateTime.now()),
              finishedAt: Value(_decodeDateTime(row['finishedAt'])),
              notifiedAt: Value(_decodeDateTime(row['notifiedAt'])),
              errorStage: Value(row['errorStage'] as String?),
              errorMessage: Value(row['errorMessage'] as String?),
              modelName: Value(row['modelName'] as String?),
              promptVersion: Value(row['promptVersion'] as String?),
            ),
          );
    }

    final aiSuggestions =
        (payload['aiSuggestions'] as List? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    for (final row in aiSuggestions) {
      await _db.into(_db.aiSuggestions).insert(
            AiSuggestionsCompanion.insert(
              id: Value(row['id'] as int),
              sourceNoteId: row['sourceNoteId'] as int,
              noteRevision: row['noteRevision'] as int,
              kind: row['kind'] as String,
              status: Value(row['status'] as String? ?? 'pending'),
              title: row['title'] as String,
              details: Value(row['details'] as String?),
              category: Value(row['category'] as String?),
              commandIntent: Value(row['commandIntent'] as String?),
              suggestedDestination:
                  Value(row['suggestedDestination'] as String?),
              dueAt: Value(_decodeDateTime(row['dueAt'])),
              startAt: Value(_decodeDateTime(row['startAt'])),
              endAt: Value(_decodeDateTime(row['endAt'])),
              repeatPattern: Value(row['repeatPattern'] as String?),
              confidence: Value((row['confidence'] as num?)?.toDouble()),
              extractedText: Value(row['extractedText'] as String?),
              appliedEntityType: Value(row['appliedEntityType'] as String?),
              appliedEntityId: Value((row['appliedEntityId'] as num?)?.toInt()),
              externalRef: Value(row['externalRef'] as String?),
              metadataJson: Value(row['metadataJson'] as String?),
              strength: Value(row['strength'] as String? ?? 'explicit'),
              surfaceState: Value(row['surfaceState'] as String? ?? 'inbox'),
              trashedAt: Value(_decodeDateTime(row['trashedAt'])),
              trashedWithSourceNote:
                  Value(row['trashedWithSourceNote'] as bool? ?? false),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
              updatedAt:
                  Value(_decodeDateTime(row['updatedAt']) ?? DateTime.now()),
            ),
          );
    }

    if (!await attachmentDirectory.exists()) {
      await attachmentDirectory.create(recursive: true);
    }
    final attachmentRows =
        (payload['noteAttachments'] as List? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    for (final row in attachmentRows) {
      final backupPath = row['backupPath'] as String?;
      if (backupPath == null) {
        throw const FormatException('Missing attachment path.');
      }
      final archivedFile = archive.findFile(backupPath);
      if (archivedFile == null || !archivedFile.isFile) {
        throw const FormatException('Missing attachment data.');
      }
      final noteId = row['noteId'] as int;
      final targetDirectory =
          Directory(p.join(attachmentDirectory.path, 'note_$noteId'));
      if (!await targetDirectory.exists()) {
        await targetDirectory.create(recursive: true);
      }
      final fileName = p.basename(backupPath);
      final outputFile = File(p.join(targetDirectory.path, fileName));
      await outputFile.writeAsBytes(archivedFile.content as List<int>,
          flush: true);
      await _db.into(_db.noteAttachments).insert(
            NoteAttachmentsCompanion.insert(
              id: Value(row['id'] as int),
              noteId: noteId,
              filePath: outputFile.path,
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
            ),
          );
    }

    final conversations =
        (payload['aiChatConversations'] as List? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    for (final row in conversations) {
      await _db.into(_db.aiChatConversations).insert(
            AiChatConversationsCompanion.insert(
              id: Value(row['id'] as int),
              title: Value(row['title'] as String? ?? 'New chat'),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
              updatedAt:
                  Value(_decodeDateTime(row['updatedAt']) ?? DateTime.now()),
            ),
          );
    }

    final messages = (payload['aiChatMessages'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in messages) {
      String? attachmentPath = row['attachmentPath'] as String?;
      final backupPath = row['attachmentBackupPath'] as String?;
      if (backupPath != null) {
        final image = archive.findFile(backupPath)!;
        final directory = Directory(p.join(attachmentDirectory.path, 'chat'));
        await directory.create(recursive: true);
        final file = File(p.join(directory.path, p.basename(backupPath)));
        await file.writeAsBytes(image.content as List<int>, flush: true);
        attachmentPath = file.path;
      } else if (attachmentPath != null && !await File(attachmentPath).exists()) {
        // Old v1 backups held only a device-specific path, never image bytes.
        attachmentPath = null;
      }
      await _db.into(_db.aiChatMessages).insert(
            AiChatMessagesCompanion.insert(
              id: Value(row['id'] as int),
              conversationId: row['conversationId'] as int,
              role: row['role'] as String,
              content: row['content'] as String,
              attachmentPath: Value(attachmentPath),
              thinking: Value(row['thinking'] as String?),
              status: Value(row['status'] as String? ?? 'sent'),
              error: Value(row['error'] as String?),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
            ),
          );
    }

    final aiModels = (payload['aiModelLibrary'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    for (final row in aiModels) {
      await _db.into(_db.aiModelLibrary).insert(
            AiModelLibraryCompanion.insert(
              modelId: row['modelId'] as String,
              displayName: row['displayName'] as String,
              modelFileName: row['modelFileName'] as String,
              quantization: row['quantization'] as String,
              runtimeCompatibilityVersion:
                  row['runtimeCompatibilityVersion'] as String,
              installSource: row['installSource'] as String,
              bundledAssetPath: Value(row['bundledAssetPath'] as String?),
              artifactManifestJson: row['artifactManifestJson'] as String,
              checksum: Value(row['checksum'] as String?),
              expectedSizeBytes: row['expectedSizeBytes'] as int,
              installState: Value(
                row['installState'] as String? ??
                    AiModelInstallState.notDownloaded,
              ),
              isActive: Value(row['isActive'] as bool? ?? false),
              isPreinstalled: Value(row['isPreinstalled'] as bool? ?? false),
              installedPath: Value(row['installedPath'] as String?),
              installedAt: Value(_decodeDateTime(row['installedAt'])),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
              updatedAt:
                  Value(_decodeDateTime(row['updatedAt']) ?? DateTime.now()),
            ),
          );
    }

    final aiRuntimeProfiles =
        (payload['aiRuntimeProfiles'] as List? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    for (final row in aiRuntimeProfiles) {
      await _db.into(_db.aiRuntimeProfiles).insert(
            AiRuntimeProfilesCompanion.insert(
              id: Value(row['id'] as int),
              deviceKey: row['deviceKey'] as String,
              modelId: row['modelId'] as String,
              appRuntimeVersion: row['appRuntimeVersion'] as String,
              osVersion: row['osVersion'] as String,
              backendType: row['backendType'] as String,
              available: Value(row['available'] as bool? ?? false),
              compatible: Value(row['compatible'] as bool? ?? false),
              successful: Value(row['successful'] as bool? ?? false),
              loadMs: Value((row['loadMs'] as num?)?.toInt() ?? 0),
              promptMs: Value((row['promptMs'] as num?)?.toInt() ?? 0),
              firstTokenMs: Value((row['firstTokenMs'] as num?)?.toInt() ?? 0),
              decodeMsPerToken:
                  Value((row['decodeMsPerToken'] as num?)?.toDouble() ?? 0),
              realisticCaseMs:
                  Value((row['realisticCaseMs'] as num?)?.toInt() ?? 0),
              memoryMb: Value((row['memoryMb'] as num?)?.toDouble() ?? 0),
              stabilityPenalty:
                  Value((row['stabilityPenalty'] as num?)?.toDouble() ?? 0),
              thermalPenalty:
                  Value((row['thermalPenalty'] as num?)?.toDouble() ?? 0),
              score: Value((row['score'] as num?)?.toDouble() ?? 0),
              failureReason: Value(row['failureReason'] as String?),
              lastBenchAt:
                  Value(_decodeDateTime(row['lastBenchAt']) ?? DateTime.now()),
            ),
          );
    }

    final aiRuntimeSelections =
        (payload['aiRuntimeSelections'] as List? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    for (final row in aiRuntimeSelections) {
      await _db.into(_db.aiRuntimeSelections).insert(
            AiRuntimeSelectionsCompanion.insert(
              id: Value(row['id'] as int),
              deviceKey: row['deviceKey'] as String,
              modelId: row['modelId'] as String,
              selectedBackend: row['selectedBackend'] as String,
              rankedBackendsJson: row['rankedBackendsJson'] as String,
              selectionReason: row['selectionReason'] as String,
              calibrationState:
                  Value(row['calibrationState'] as String? ?? 'never_run'),
              calibrationVersion: row['calibrationVersion'] as String,
              performanceMode:
                  Value(row['performanceMode'] as String? ?? 'balanced'),
              manualOverrideBackend:
                  Value(row['manualOverrideBackend'] as String?),
              lastFallbackReason: Value(row['lastFallbackReason'] as String?),
              lastBenchAt: Value(_decodeDateTime(row['lastBenchAt'])),
              lastWarmAt: Value(_decodeDateTime(row['lastWarmAt'])),
              updatedAt:
                  Value(_decodeDateTime(row['updatedAt']) ?? DateTime.now()),
            ),
          );
    }

    final aiRuntimeEvents =
        (payload['aiRuntimeEvents'] as List? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    for (final row in aiRuntimeEvents) {
      await _db.into(_db.aiRuntimeEvents).insert(
            AiRuntimeEventsCompanion.insert(
              id: Value(row['id'] as int),
              deviceKey: row['deviceKey'] as String,
              modelId: row['modelId'] as String,
              backendType: Value(row['backendType'] as String?),
              eventType: row['eventType'] as String,
              details: row['details'] as String,
              failureReason: Value(row['failureReason'] as String?),
              createdAt:
                  Value(_decodeDateTime(row['createdAt']) ?? DateTime.now()),
            ),
          );
    }
  }

  List<_ImportedNoteDraft> _parseImportedNotes(String input) {
    if (!input.startsWith('{') && !input.startsWith('[')) {
      return <_ImportedNoteDraft>[_ImportedNoteDraft.fromPlainText(input)];
    }

    final decoded = jsonDecode(input);
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((item) =>
              _ImportedNoteDraft.fromJson(item.cast<String, dynamic>()))
          .toList(growable: false);
    }
    if (decoded is Map<String, dynamic>) {
      if (decoded.containsKey('notes') && decoded['notes'] is List) {
        return (decoded['notes'] as List)
            .whereType<Map>()
            .map((item) =>
                _ImportedNoteDraft.fromJson(item.cast<String, dynamic>()))
            .toList(growable: false);
      }
      return <_ImportedNoteDraft>[_ImportedNoteDraft.fromJson(decoded)];
    }
    throw const FormatException('Unsupported note import JSON.');
  }

  Map<String, dynamic> _encodeNote(Note note) {
    return {
      'id': note.id,
      'title': note.title,
      'originalText': note.originalText,
      'refinedText': note.refinedText,
      'aiStatus': note.aiStatus,
      'aiError': note.aiError,
      'aiRevision': note.aiRevision,
      'aiPrimaryKind': note.aiPrimaryKind,
      'aiPrimaryCategory': note.aiPrimaryCategory,
      'aiConfidence': note.aiConfidence,
      'aiIntentClass': note.aiIntentClass,
      'aiDecisionReason': note.aiDecisionReason,
      'lastAiProcessedAt': _encodeDateTime(note.lastAiProcessedAt),
      'createdAt': _encodeDateTime(note.createdAt),
      'updatedAt': _encodeDateTime(note.updatedAt),
      'tags': note.tags,
      'manualOrder': note.manualOrder,
      'isPinned': note.isPinned,
      'isArchived': note.isArchived,
      'trashedAt': _encodeDateTime(note.trashedAt),
      'colorIndex': note.colorIndex,
      'isChecklist': note.isChecklist,
    };
  }

  Map<String, dynamic> _encodeTask(Task task) {
    return {
      'id': task.id,
      'sourceNoteId': task.sourceNoteId,
      'title': task.title,
      'details': task.details,
      'dueAt': _encodeDateTime(task.dueAt),
      'reminderAt': _encodeDateTime(task.reminderAt),
      'status': task.status,
      'category': task.category,
      'placement': task.placement,
      'priority': task.priority,
      'archivedAt': _encodeDateTime(task.archivedAt),
      'trashedAt': _encodeDateTime(task.trashedAt),
      'manualOrder': task.manualOrder,
    };
  }

  Map<String, dynamic> _encodeRoutine(RoutineItem routine) {
    return {
      'id': routine.id,
      'sourceNoteId': routine.sourceNoteId,
      'title': routine.title,
      'details': routine.details,
      'repeatPattern': routine.repeatPattern,
      'repeatDaysCsv': routine.repeatDaysCsv,
      'reminderMinutes': routine.reminderMinutes,
      'createdAt': _encodeDateTime(routine.createdAt),
      'manualOrder': routine.manualOrder,
      'archived': routine.archived,
      'trashedAt': _encodeDateTime(routine.trashedAt),
    };
  }

  Map<String, dynamic> _encodeRoutineLog(RoutineLog log) {
    return {
      'id': log.id,
      'routineItemId': log.routineItemId,
      'dayKey': log.dayKey,
      'completed': log.completed,
      'completedAt': _encodeDateTime(log.completedAt),
    };
  }

  Map<String, dynamic> _encodeEventSuggestion(EventSuggestion suggestion) {
    return {
      'id': suggestion.id,
      'sourceNoteId': suggestion.sourceNoteId,
      'title': suggestion.title,
      'startAt': _encodeDateTime(suggestion.startAt),
      'endAt': _encodeDateTime(suggestion.endAt),
      'confirmedToCalendar': suggestion.confirmedToCalendar,
    };
  }

  Map<String, dynamic> _encodeAiJob(AiJob job) {
    return {
      'id': job.id,
      'noteId': job.noteId,
      'noteRevision': job.noteRevision,
      'status': job.status,
      'startedAt': _encodeDateTime(job.startedAt),
      'finishedAt': _encodeDateTime(job.finishedAt),
      'notifiedAt': _encodeDateTime(job.notifiedAt),
      'errorStage': job.errorStage,
      'errorMessage': job.errorMessage,
      'modelName': job.modelName,
      'promptVersion': job.promptVersion,
    };
  }

  Map<String, dynamic> _encodeAiSuggestion(AiSuggestionEntry suggestion) {
    return {
      'id': suggestion.id,
      'sourceNoteId': suggestion.sourceNoteId,
      'noteRevision': suggestion.noteRevision,
      'kind': suggestion.kind,
      'status': suggestion.status,
      'title': suggestion.title,
      'details': suggestion.details,
      'category': suggestion.category,
      'commandIntent': suggestion.commandIntent,
      'suggestedDestination': suggestion.suggestedDestination,
      'dueAt': _encodeDateTime(suggestion.dueAt),
      'startAt': _encodeDateTime(suggestion.startAt),
      'endAt': _encodeDateTime(suggestion.endAt),
      'repeatPattern': suggestion.repeatPattern,
      'confidence': suggestion.confidence,
      'extractedText': suggestion.extractedText,
      'appliedEntityType': suggestion.appliedEntityType,
      'appliedEntityId': suggestion.appliedEntityId,
      'externalRef': suggestion.externalRef,
      'metadataJson': suggestion.metadataJson,
      'strength': suggestion.strength,
      'surfaceState': suggestion.surfaceState,
      'trashedAt': _encodeDateTime(suggestion.trashedAt),
      'trashedWithSourceNote': suggestion.trashedWithSourceNote,
      'createdAt': _encodeDateTime(suggestion.createdAt),
      'updatedAt': _encodeDateTime(suggestion.updatedAt),
    };
  }

  Map<String, dynamic> _encodeLabel(AppLabel label) {
    return {
      'name': label.name,
      'defaultColorIndex': label.defaultColorIndex,
      'createdAt': _encodeDateTime(label.createdAt),
    };
  }

  Map<String, dynamic> _encodePinnedLabel(PinnedLabel label) {
    return {
      'label': label.label,
      'createdAt': _encodeDateTime(label.createdAt),
    };
  }

  Map<String, dynamic> _encodeConversation(AiChatConversation conversation) {
    return {
      'id': conversation.id,
      'title': conversation.title,
      'createdAt': _encodeDateTime(conversation.createdAt),
      'updatedAt': _encodeDateTime(conversation.updatedAt),
    };
  }

  Map<String, dynamic> _encodeMessage(AiChatMessage message) {
    return {
      'id': message.id,
      'conversationId': message.conversationId,
      'role': message.role,
      'content': message.content,
      'attachmentPath': message.attachmentPath,
      'thinking': message.thinking,
      'status': message.status,
      'error': message.error,
      'createdAt': _encodeDateTime(message.createdAt),
    };
  }

  Map<String, dynamic> _encodeAiModel(AiManagedModel model) {
    return {
      'modelId': model.modelId,
      'displayName': model.displayName,
      'modelFileName': model.modelFileName,
      'quantization': model.quantization,
      'runtimeCompatibilityVersion': model.runtimeCompatibilityVersion,
      'installSource': model.installSource,
      'bundledAssetPath': model.bundledAssetPath,
      'artifactManifestJson': model.artifactManifestJson,
      'checksum': model.checksum,
      'expectedSizeBytes': model.expectedSizeBytes,
      'installState': model.installState,
      'isActive': model.isActive,
      'isPreinstalled': model.isPreinstalled,
      'installedPath': model.installedPath,
      'installedAt': _encodeDateTime(model.installedAt),
      'createdAt': _encodeDateTime(model.createdAt),
      'updatedAt': _encodeDateTime(model.updatedAt),
    };
  }

  Map<String, dynamic> _encodeAiRuntimeProfile(AiRuntimeProfileRecord profile) {
    return {
      'id': profile.id,
      'deviceKey': profile.deviceKey,
      'modelId': profile.modelId,
      'appRuntimeVersion': profile.appRuntimeVersion,
      'osVersion': profile.osVersion,
      'backendType': profile.backendType,
      'available': profile.available,
      'compatible': profile.compatible,
      'successful': profile.successful,
      'loadMs': profile.loadMs,
      'promptMs': profile.promptMs,
      'firstTokenMs': profile.firstTokenMs,
      'decodeMsPerToken': profile.decodeMsPerToken,
      'realisticCaseMs': profile.realisticCaseMs,
      'memoryMb': profile.memoryMb,
      'stabilityPenalty': profile.stabilityPenalty,
      'thermalPenalty': profile.thermalPenalty,
      'score': profile.score,
      'failureReason': profile.failureReason,
      'lastBenchAt': _encodeDateTime(profile.lastBenchAt),
    };
  }

  Map<String, dynamic> _encodeAiRuntimeSelection(
    AiRuntimeSelectionRecord selection,
  ) {
    return {
      'id': selection.id,
      'deviceKey': selection.deviceKey,
      'modelId': selection.modelId,
      'selectedBackend': selection.selectedBackend,
      'rankedBackendsJson': selection.rankedBackendsJson,
      'selectionReason': selection.selectionReason,
      'calibrationState': selection.calibrationState,
      'calibrationVersion': selection.calibrationVersion,
      'performanceMode': selection.performanceMode,
      'manualOverrideBackend': selection.manualOverrideBackend,
      'lastFallbackReason': selection.lastFallbackReason,
      'lastBenchAt': _encodeDateTime(selection.lastBenchAt),
      'lastWarmAt': _encodeDateTime(selection.lastWarmAt),
      'updatedAt': _encodeDateTime(selection.updatedAt),
    };
  }

  Map<String, dynamic> _encodeAiRuntimeEvent(AiRuntimeEventRecord event) {
    return {
      'id': event.id,
      'deviceKey': event.deviceKey,
      'modelId': event.modelId,
      'backendType': event.backendType,
      'eventType': event.eventType,
      'details': event.details,
      'failureReason': event.failureReason,
      'createdAt': _encodeDateTime(event.createdAt),
    };
  }

  String? _encodeDateTime(DateTime? value) => value?.toIso8601String();

  DateTime? _decodeDateTime(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }

  bool _isSupportedExportedNotePath(String filePath) {
    final extension = p.extension(filePath).toLowerCase();
    return extension == '.txt' || extension == '.md' || extension == '.json';
  }
}

Future<Directory> _defaultBackupsDirectory() async {
  final documentsDirectory = await getApplicationDocumentsDirectory();
  return Directory(p.join(documentsDirectory.path, 'backups'));
}

Future<Directory> _defaultAttachmentsDirectory() async {
  final documentsDirectory = await getApplicationDocumentsDirectory();
  return Directory(p.join(documentsDirectory.path, 'note_attachments'));
}

Future<Directory> _defaultExportsDirectory() async {
  final documentsDirectory = await getApplicationDocumentsDirectory();
  return Directory(p.join(documentsDirectory.path, 'exports'));
}

class _ImportedNoteDraft {
  const _ImportedNoteDraft({
    required this.title,
    required this.originalText,
    required this.refinedText,
    required this.labels,
    required this.colorIndex,
    required this.isPinned,
    required this.isArchived,
  });

  final String title;
  final String originalText;
  final String? refinedText;
  final List<String> labels;
  final int? colorIndex;
  final bool isPinned;
  final bool isArchived;

  factory _ImportedNoteDraft.fromPlainText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('No note content provided.');
    }
    return _ImportedNoteDraft(
      title: _deriveTitle(trimmed),
      originalText: trimmed,
      refinedText: null,
      labels: const <String>[],
      colorIndex: null,
      isPinned: false,
      isArchived: false,
    );
  }

  factory _ImportedNoteDraft.fromJson(Map<String, dynamic> json) {
    final originalText = (json['originalText'] ??
            json['text'] ??
            json['content'] ??
            json['body'])
        ?.toString()
        .trim();
    if (originalText == null || originalText.isEmpty) {
      throw const FormatException('Each imported note needs text content.');
    }

    final labelsSource = json['labels'] ?? json['tags'];
    final labels = labelsSource is List
        ? labelsSource.map((item) => item.toString()).toList(growable: false)
        : labelsSource is String
            ? labelsSource
                .split(',')
                .map((item) => item.trim())
                .where((item) => item.isNotEmpty)
                .toList(growable: false)
            : const <String>[];

    return _ImportedNoteDraft(
      title:
          (json['title'] ?? json['name'])?.toString().trim().isNotEmpty == true
              ? (json['title'] ?? json['name']).toString().trim()
              : _deriveTitle(originalText),
      originalText: originalText,
      refinedText: json['refinedText']?.toString(),
      labels: labels,
      colorIndex: (json['colorIndex'] as num?)?.toInt(),
      isPinned: json['isPinned'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
    );
  }

  static String _deriveTitle(String text) {
    final firstLine = text
        .split(RegExp(r'[\r\n]+'))
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => text.trim());
    return firstLine.length <= 48
        ? firstLine
        : '${firstLine.substring(0, 45).trimRight()}...';
  }
}
