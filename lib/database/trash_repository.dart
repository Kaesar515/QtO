import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/ai_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';

final trashRepositoryProvider = Provider<TrashRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return TrashRepository(db);
});

class TrashPurgeResult {
  const TrashPurgeResult({
    required this.notes,
    required this.tasks,
    required this.routines,
    required this.suggestions,
  });

  final int notes;
  final int tasks;
  final int routines;
  final int suggestions;

  int get total => notes + tasks + routines + suggestions;
}

class TrashRepository {
  TrashRepository(this.db);

  static const retention = Duration(days: 30);

  final AppDatabase db;

  Future<TrashPurgeResult> purgeExpiredTrash({DateTime? now}) async {
    final referenceNow = now ?? DateTime.now();
    final cutoff = referenceNow.subtract(retention);
    final notesRepository = NotesRepository(db);
    final tasksRepository = TasksRepository(db);
    final routinesRepository = RoutinesRepository(db);
    final aiRepository = AiRepository(db);

    final expiredNotes = await (db.select(db.notes)
          ..where(
            (t) =>
                t.trashedAt.isNotNull() &
                t.trashedAt.isSmallerThanValue(cutoff),
          ))
        .get();

    var purgedNotes = 0;
    for (final note in expiredNotes) {
      purgedNotes += await notesRepository.permanentlyDeleteNote(note.id);
    }

    final purgedTasks = await tasksRepository.purgeTrashedTasksBefore(cutoff);
    final purgedRoutines =
        await routinesRepository.purgeTrashedRoutinesBefore(cutoff);
    final purgedSuggestions =
        await aiRepository.purgeTrashedSuggestionsBefore(cutoff);

    return TrashPurgeResult(
      notes: purgedNotes,
      tasks: purgedTasks,
      routines: purgedRoutines,
      suggestions: purgedSuggestions,
    );
  }
}
