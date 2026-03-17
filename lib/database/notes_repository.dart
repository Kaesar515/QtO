import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/database/app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError());

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return NotesRepository(db);
});

class NotesRepository {
  final AppDatabase db;
  NotesRepository(this.db);

  Stream<List<Note>> watchAllNotes() {
    return (db.select(db.notes)..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch();
  }

  Future<int> addNote(
    String title,
    String originalText, {
    String? refinedText,
    String? tags,
    String aiStatus = AiNoteStatus.queued,
    String? aiError,
  }) {
    return db.into(db.notes).insert(NotesCompanion.insert(
      title: title,
      originalText: originalText,
      refinedText: Value(refinedText),
      aiStatus: Value(aiStatus),
      aiError: Value(aiError),
      tags: Value(tags),
    ));
  }

  Future<Note?> getNoteById(int id) {
    return (db.select(db.notes)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<bool> updateNote(Note note) {
    return db.update(db.notes).replace(note);
  }

  Future<int> deleteNote(int id) {
    return (db.delete(db.notes)..where((t) => t.id.equals(id))).go();
  }
}
