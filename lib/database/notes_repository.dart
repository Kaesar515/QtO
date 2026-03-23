import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError());

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return NotesRepository(db);
});

final noteAttachmentsByNoteProvider =
    StreamProvider.autoDispose<Map<int, List<NoteAttachment>>>((ref) {
  return ref.watch(notesRepositoryProvider).watchAllAttachmentsByNote();
});

final noteAttachmentsProvider =
    StreamProvider.autoDispose.family<List<NoteAttachment>, int>((ref, noteId) {
  return ref.watch(notesRepositoryProvider).watchAttachmentsForNote(noteId);
});

/// Current search query for the notes screen.
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Currently selected label filter (null = "All Notes").
final selectedLabelProvider = StateProvider<String?>((ref) => null);

typedef NoteAttachmentsDirectoryResolver = Future<Directory> Function();

class NotesRepository {
  final AppDatabase db;
  final NoteAttachmentsDirectoryResolver _attachmentsDirectoryResolver;

  NotesRepository(
    this.db, {
    NoteAttachmentsDirectoryResolver? attachmentsDirectoryResolver,
  }) : _attachmentsDirectoryResolver =
           attachmentsDirectoryResolver ?? _defaultNoteAttachmentsDirectory;

  // --- Watchers ---

  /// Watch all non-archived notes, pinned first, then by updatedAt desc.
  Stream<List<Note>> watchActiveNotes() {
    return (db.select(db.notes)
          ..where((t) => t.isArchived.equals(false))
          ..orderBy([
            (t) => OrderingTerm.desc(t.isPinned),
            (t) => OrderingTerm.asc(t.manualOrder),
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  /// Legacy: watch all notes (including archived).
  Stream<List<Note>> watchAllNotes() {
    return (db.select(db.notes)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch();
  }

  /// Watch distinct tags across all notes. Returns a flat list of unique tag strings.
  Stream<List<String>> watchLabels() {
    final query = db.selectOnly(db.notes, distinct: true)
      ..addColumns([db.notes.tags])
      ..where(db.notes.tags.isNotNull());

    return query.watch().map((rows) {
      final tagSet = <String>{};
      for (final row in rows) {
        final raw = row.read(db.notes.tags);
        if (raw != null && raw.isNotEmpty) {
          tagSet.addAll(raw.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty));
        }
      }
      final sorted = tagSet.toList()..sort();
      return sorted;
    });
  }

  Stream<List<NoteAttachment>> watchAttachmentsForNote(int noteId) {
    return (db.select(db.noteAttachments)
          ..where((t) => t.noteId.equals(noteId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Stream<Map<int, List<NoteAttachment>>> watchAllAttachmentsByNote() {
    return (db.select(db.noteAttachments)
          ..orderBy([
            (t) => OrderingTerm.asc(t.noteId),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch()
        .map((rows) {
          final map = <int, List<NoteAttachment>>{};
          for (final attachment in rows) {
            map.putIfAbsent(attachment.noteId, () => <NoteAttachment>[])
                .add(attachment);
          }
          return map;
        });
  }

  // --- CRUD ---

  Future<int> addNote(
    String title,
    String originalText, {
    String? refinedText,
    String? tags,
    String aiStatus = AiNoteStatus.queued,
    String? aiError,
    int aiRevision = 0,
    String? aiPrimaryKind,
    String? aiPrimaryCategory,
    double? aiConfidence,
    String? aiIntentClass,
    String? aiDecisionReason,
    DateTime? lastAiProcessedAt,
    int? manualOrder,
    bool isPinned = false,
    bool isArchived = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    Iterable<String> attachmentSourcePaths = const <String>[],
  }) async {
    final now = DateTime.now();
    final created = createdAt ?? now;
    final updated = updatedAt ?? created;
    final resolvedOrder = manualOrder ?? await _nextManualOrder();
    final noteId = await db.into(db.notes).insert(NotesCompanion.insert(
      title: title,
      originalText: originalText,
      refinedText: Value(refinedText),
      aiStatus: Value(aiStatus),
      aiError: Value(aiError),
      aiRevision: Value(aiRevision),
      aiPrimaryKind: Value(aiPrimaryKind),
      aiPrimaryCategory: Value(aiPrimaryCategory),
      aiConfidence: Value(aiConfidence),
      aiIntentClass: Value(aiIntentClass),
      aiDecisionReason: Value(aiDecisionReason),
      lastAiProcessedAt: Value(lastAiProcessedAt),
      createdAt: Value(created),
      updatedAt: Value(updated),
      tags: Value(tags),
      manualOrder: Value(resolvedOrder),
      isPinned: Value(isPinned),
      isArchived: Value(isArchived),
    ));
    await addAttachmentsToNote(
      noteId: noteId,
      attachmentSourcePaths: attachmentSourcePaths,
      touchNote: false,
    );
    return noteId;
  }

  Future<Note?> getNoteById(int id) {
    return (db.select(db.notes)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<List<NoteAttachment>> getAttachmentsForNote(int noteId) {
    return (db.select(db.noteAttachments)
          ..where((t) => t.noteId.equals(noteId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<bool> updateNote(Note note) {
    // Always bump updatedAt on update.
    final updated = note.copyWith(updatedAt: DateTime.now());
    return db.update(db.notes).replace(updated);
  }

  Future<Note?> appendTextToNote({
    required int noteId,
    required String text,
    Iterable<String> attachmentSourcePaths = const <String>[],
  }) async {
    final note = await getNoteById(noteId);
    if (note == null) return null;

    final normalized = text.trim();
    final normalizedAttachmentPaths = _normalizeAttachmentPaths(
      attachmentSourcePaths,
    );
    if (normalized.isEmpty && normalizedAttachmentPaths.isEmpty) {
      return note;
    }

    var updated = note;
    if (normalized.isNotEmpty) {
      final mergedText = [
        note.originalText.trimRight(),
        normalized,
      ].where((item) => item.isNotEmpty).join('\n\n');

      updated = note.copyWith(
        originalText: mergedText,
        refinedText: const Value(null),
        aiStatus: AiNoteStatus.queued,
        aiError: const Value(null),
        updatedAt: DateTime.now(),
      );
      await db.update(db.notes).replace(updated);
    } else if (normalizedAttachmentPaths.isNotEmpty) {
      updated = note.copyWith(updatedAt: DateTime.now());
      await db.update(db.notes).replace(updated);
    }

    if (normalizedAttachmentPaths.isNotEmpty) {
      await addAttachmentsToNote(
        noteId: noteId,
        attachmentSourcePaths: normalizedAttachmentPaths,
      );
    }
    return updated;
  }

  Future<int> deleteNote(int id, {bool deleteFiles = true}) async {
    final attachmentPaths = deleteFiles
        ? (await getAttachmentsForNote(id))
              .map((attachment) => attachment.filePath)
              .toList(growable: false)
        : const <String>[];

    final deletedCount =
        await (db.delete(db.notes)..where((t) => t.id.equals(id))).go();
    if (deletedCount > 0 && deleteFiles && attachmentPaths.isNotEmpty) {
      await deleteAttachmentFiles(attachmentPaths);
    }
    return deletedCount;
  }

  Future<List<NoteAttachment>> addAttachmentsToNote({
    required int noteId,
    required Iterable<String> attachmentSourcePaths,
    bool touchNote = true,
  }) async {
    final normalizedPaths = _normalizeAttachmentPaths(attachmentSourcePaths);
    if (normalizedPaths.isEmpty) {
      return getAttachmentsForNote(noteId);
    }

    for (final sourcePath in normalizedPaths) {
      final storedPath = await _copyAttachmentToManagedStorage(
        noteId: noteId,
        sourcePath: sourcePath,
      );
      if (storedPath == null) continue;

      await db.into(db.noteAttachments).insert(
            NoteAttachmentsCompanion.insert(
              noteId: noteId,
              filePath: storedPath,
            ),
          );
    }

    if (touchNote) {
      await _touchNote(noteId);
    }

    return getAttachmentsForNote(noteId);
  }

  Future<void> syncAttachments({
    required int noteId,
    required Iterable<int> keptAttachmentIds,
    Iterable<String> newAttachmentSourcePaths = const <String>[],
  }) async {
    final keepIds = keptAttachmentIds.toSet();
    final existingAttachments = await getAttachmentsForNote(noteId);
    final toRemove = existingAttachments
        .where((attachment) => !keepIds.contains(attachment.id))
        .toList(growable: false);
    final normalizedNewPaths = _normalizeAttachmentPaths(newAttachmentSourcePaths);

    if (toRemove.isEmpty && normalizedNewPaths.isEmpty) {
      return;
    }

    if (toRemove.isNotEmpty) {
      await (db.delete(db.noteAttachments)
            ..where((t) => t.id.isIn(toRemove.map((item) => item.id))))
          .go();
      await deleteAttachmentFiles(toRemove.map((item) => item.filePath));
    }

    if (normalizedNewPaths.isNotEmpty) {
      await addAttachmentsToNote(
        noteId: noteId,
        attachmentSourcePaths: normalizedNewPaths,
      );
    } else {
      await _touchNote(noteId);
    }
  }

  Future<void> deleteAttachmentFiles(Iterable<String> filePaths) async {
    for (final filePath in filePaths) {
      if (filePath.trim().isEmpty) continue;
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> replaceManualOrder(List<int> orderedIds) async {
    await db.batch((batch) {
      for (var index = 0; index < orderedIds.length; index++) {
        batch.update(
          db.notes,
          NotesCompanion(manualOrder: Value(index)),
          where: (table) => table.id.equals(orderedIds[index]),
        );
      }
    });
  }

  // --- Pin / Archive / Duplicate ---

  Future<void> togglePin(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    await db.update(db.notes).replace(
      note.copyWith(isPinned: !note.isPinned, updatedAt: DateTime.now()),
    );
  }

  Future<void> toggleArchive(int id) async {
    final note = await getNoteById(id);
    if (note == null) return;
    await db.update(db.notes).replace(
      note.copyWith(isArchived: !note.isArchived, updatedAt: DateTime.now()),
    );
  }

  Future<int> duplicateNote(int id) async {
    final note = await getNoteById(id);
    if (note == null) throw Exception('Note not found');
    final attachments = await getAttachmentsForNote(id);
    final now = DateTime.now();
    final order = await _nextManualOrder();
    final duplicateId = await db.into(db.notes).insert(NotesCompanion.insert(
      title: '${note.title} (copy)',
      originalText: note.originalText,
      refinedText: Value(note.refinedText),
      aiStatus: Value(note.aiStatus),
      aiError: Value(note.aiError),
      aiRevision: Value(note.aiRevision),
      aiPrimaryKind: Value(note.aiPrimaryKind),
      aiPrimaryCategory: Value(note.aiPrimaryCategory),
      aiConfidence: Value(note.aiConfidence),
      aiIntentClass: Value(note.aiIntentClass),
      aiDecisionReason: Value(note.aiDecisionReason),
      lastAiProcessedAt: Value(note.lastAiProcessedAt),
      createdAt: Value(now),
      updatedAt: Value(now),
      tags: Value(note.tags),
      manualOrder: Value(order),
      isPinned: Value(note.isPinned),
      isArchived: Value(note.isArchived),
    ));
    if (attachments.isNotEmpty) {
      await addAttachmentsToNote(
        noteId: duplicateId,
        attachmentSourcePaths: attachments.map((item) => item.filePath),
        touchNote: false,
      );
    }
    return duplicateId;
  }

  Future<void> mergeTags(int noteId, Iterable<String> tags) async {
    final note = await getNoteById(noteId);
    if (note == null) return;

    final merged = <String>{
      ...?note.tags
          ?.split(',')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty),
      ...tags.map((item) => item.trim()).where((item) => item.isNotEmpty),
    }.toList()
      ..sort();

    await db.update(db.notes).replace(
          note.copyWith(
            tags: Value(merged.isEmpty ? null : merged.join(', ')),
            updatedAt: DateTime.now(),
          ),
        );
  }

  Future<int> _nextManualOrder() async {
    final maxExpr = db.notes.manualOrder.max();
    final query = db.selectOnly(db.notes)..addColumns([maxExpr]);
    final row = await query.getSingleOrNull();
    final currentMax = row?.read(maxExpr);
    return (currentMax ?? -1) + 1;
  }

  Future<void> _touchNote(int noteId) async {
    final note = await getNoteById(noteId);
    if (note == null) return;
    await db.update(db.notes).replace(note.copyWith(updatedAt: DateTime.now()));
  }

  Future<String?> _copyAttachmentToManagedStorage({
    required int noteId,
    required String sourcePath,
  }) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      return null;
    }

    final attachmentsRoot = await _attachmentsDirectoryResolver();
    if (!await attachmentsRoot.exists()) {
      await attachmentsRoot.create(recursive: true);
    }

    final noteDirectory = Directory(p.join(attachmentsRoot.path, 'note_$noteId'));
    if (!await noteDirectory.exists()) {
      await noteDirectory.create(recursive: true);
    }

    final sanitizedName = _sanitizeAttachmentFileName(p.basename(sourcePath));
    final destinationPath = p.join(
      noteDirectory.path,
      '${DateTime.now().microsecondsSinceEpoch}_$sanitizedName',
    );
    final copiedFile = await sourceFile.copy(destinationPath);
    return copiedFile.path;
  }

  List<String> _normalizeAttachmentPaths(Iterable<String> attachmentSourcePaths) {
    return attachmentSourcePaths
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  String _sanitizeAttachmentFileName(String fileName) {
    return fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
  }
}

Future<Directory> _defaultNoteAttachmentsDirectory() async {
  final documentsDirectory = await getApplicationDocumentsDirectory();
  return Directory(p.join(documentsDirectory.path, 'note_attachments'));
}
