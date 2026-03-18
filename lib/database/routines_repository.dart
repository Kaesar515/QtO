import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final routinesRepositoryProvider = Provider<RoutinesRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return RoutinesRepository(db);
});

class RoutinesRepository {
  final AppDatabase db;
  RoutinesRepository(this.db);

  Stream<List<RoutineItem>> watchAllActiveRoutines() {
    return (db.select(db.routineItems)
          ..where((t) => t.archived.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<int> addRoutine({
    int? sourceNoteId,
    required String title,
    String? details,
    String repeatPattern = 'daily',
  }) {
    return db.into(db.routineItems).insert(RoutineItemsCompanion.insert(
          sourceNoteId: Value(sourceNoteId),
          title: title,
          details: Value(details),
          repeatPattern: Value(repeatPattern),
        ));
  }

  Future<int> archiveRoutine(int routineId) {
    return (db.update(db.routineItems)..where((t) => t.id.equals(routineId)))
        .write(const RoutineItemsCompanion(archived: Value(true)));
  }

  Future<int> deleteRoutine(int id) {
    // Delete logs first to maintain integrity
    (db.delete(db.routineLogs)..where((l) => l.routineItemId.equals(id))).go();
    return (db.delete(db.routineItems)..where((t) => t.id.equals(id))).go();
  }

  // --- Logs & Tracking ---

  Stream<List<RoutineLog>> watchLogsForDay(DateTime date) {
    final dayKey =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
    return (db.select(db.routineLogs)..where((t) => t.dayKey.equals(dayKey)))
        .watch();
  }

  Future<void> toggleRoutineCompletion(
      int routineId, DateTime date, bool completed) async {
    final dayKey =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    // Check if log exists
    final existingLog = await (db.select(db.routineLogs)
          ..where((t) =>
              t.routineItemId.equals(routineId) & t.dayKey.equals(dayKey)))
        .getSingleOrNull();

    if (existingLog != null) {
      // Update
      await (db.update(db.routineLogs)
            ..where((t) => t.id.equals(existingLog.id)))
          .write(RoutineLogsCompanion(
        completed: Value(completed),
        completedAt: Value(completed ? DateTime.now() : null),
      ));
    } else {
      // Insert
      await db.into(db.routineLogs).insert(RoutineLogsCompanion.insert(
            routineItemId: routineId,
            dayKey: dayKey,
            completed: Value(completed),
            completedAt: Value(completed ? DateTime.now() : null),
          ));
    }
  }
}
