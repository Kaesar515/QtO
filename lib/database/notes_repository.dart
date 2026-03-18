import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError());

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return NotesRepository(db);
});

/// Current search query for the notes screen.
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Currently selected label filter (null = "All Notes").
final selectedLabelProvider = StateProvider<String?>((ref) => null);

class NotesRepository {
  final AppDatabase db;
  NotesRepository(this.db);

  // --- Watchers ---

  /// Watch all non-archived notes, pinned first, then by updatedAt desc.
  Stream<List<Note>> watchActiveNotes() {
    return (db.select(db.notes)
          ..where((t) => t.isArchived.equals(false))
          ..orderBy([
            (t) => OrderingTerm.desc(t.isPinned),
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

  // --- CRUD ---

  Future<int> addNote(
    String title,
    String originalText, {
    String? refinedText,
    String? tags,
    String aiStatus = AiNoteStatus.queued,
    String? aiError,
  }) {
    final now = DateTime.now();
    return db.into(db.notes).insert(NotesCompanion.insert(
      title: title,
      originalText: originalText,
      refinedText: Value(refinedText),
      aiStatus: Value(aiStatus),
      aiError: Value(aiError),
      createdAt: Value(now),
      updatedAt: Value(now),
      tags: Value(tags),
    ));
  }

  Future<Note?> getNoteById(int id) {
    return (db.select(db.notes)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<bool> updateNote(Note note) {
    // Always bump updatedAt on update.
    final updated = note.copyWith(updatedAt: DateTime.now());
    return db.update(db.notes).replace(updated);
  }

  Future<int> deleteNote(int id) {
    return (db.delete(db.notes)..where((t) => t.id.equals(id))).go();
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
    final now = DateTime.now();
    return db.into(db.notes).insert(NotesCompanion.insert(
      title: '${note.title} (copy)',
      originalText: note.originalText,
      refinedText: Value(note.refinedText),
      aiStatus: Value(note.aiStatus),
      aiError: Value(note.aiError),
      createdAt: Value(now),
      updatedAt: Value(now),
      tags: Value(note.tags),
    ));
  }
}
