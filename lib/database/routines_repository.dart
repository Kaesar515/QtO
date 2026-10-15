import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';

final routinesRepositoryProvider = Provider<RoutinesRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return RoutinesRepository(db);
});

class RoutinesRepository {
  final AppDatabase db;
  RoutinesRepository(this.db);

  Stream<List<RoutineItem>> watchAllActiveRoutines() {
    return (db.select(db.routineItems)
          ..where((t) => t.archived.equals(false) & t.trashedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.manualOrder),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch();
  }

  Stream<List<RoutineItem>> watchArchivedRoutines() {
    return (db.select(db.routineItems)
          ..where((t) => t.archived.equals(true) & t.trashedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.manualOrder),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Stream<List<RoutineItem>> watchTrashedRoutines() {
    return (db.select(db.routineItems)
          ..where((t) => t.trashedAt.isNotNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.trashedAt),
            (t) => OrderingTerm.asc(t.title),
          ]))
        .watch();
  }

  Stream<List<RoutineLog>> watchAllLogs() {
    return (db.select(db.routineLogs)
          ..orderBy([(t) => OrderingTerm.desc(t.dayKey)]))
        .watch();
  }

  Future<int> addRoutine({
    int? sourceNoteId,
    required String title,
    String? details,
    String repeatPattern = 'daily',
    String? repeatDaysCsv,
    int? scheduledMinutes,
    int? reminderMinutes,
  }) async {
    final resolvedOrder = await _nextManualOrder();
    return db.into(db.routineItems).insert(RoutineItemsCompanion.insert(
          sourceNoteId: Value(sourceNoteId),
          title: title,
          details: Value(details),
          repeatPattern: Value(repeatPattern),
          repeatDaysCsv: Value(repeatDaysCsv),
          scheduledMinutes: Value(scheduledMinutes),
          reminderMinutes: Value(reminderMinutes),
          manualOrder: Value(resolvedOrder),
        ));
  }

  Future<int> updateRoutine({
    required int routineId,
    required String title,
    String? details,
    required String repeatPattern,
    String? repeatDaysCsv,
    int? scheduledMinutes,
    int? reminderMinutes,
  }) {
    return (db.update(db.routineItems)..where((t) => t.id.equals(routineId)))
        .write(
      RoutineItemsCompanion(
        title: Value(title),
        details: Value(details),
        repeatPattern: Value(repeatPattern),
        repeatDaysCsv: Value(repeatDaysCsv),
        scheduledMinutes: Value(scheduledMinutes),
        reminderMinutes: Value(reminderMinutes),
      ),
    );
  }

  Future<int> archiveRoutine(int routineId) {
    return (db.update(db.routineItems)..where((t) => t.id.equals(routineId)))
        .write(const RoutineItemsCompanion(archived: Value(true)));
  }

  Future<int> restoreRoutine(int routineId) {
    return (db.update(db.routineItems)..where((t) => t.id.equals(routineId)))
        .write(const RoutineItemsCompanion(archived: Value(false)));
  }

  Future<int> deleteRoutine(int id) => moveRoutineToTrash(id);

  Future<int> moveRoutineToTrash(int id, {DateTime? now}) {
    return (db.update(db.routineItems)..where((t) => t.id.equals(id))).write(
      RoutineItemsCompanion(
        trashedAt: Value(now ?? DateTime.now()),
      ),
    );
  }

  Future<int> restoreRoutineFromTrash(int id) {
    return (db.update(db.routineItems)..where((t) => t.id.equals(id))).write(
      const RoutineItemsCompanion(trashedAt: Value(null)),
    );
  }

  Future<int> permanentlyDeleteRoutine(int id) async {
    var removed = 0;
    await db.transaction(() async {
      await (db.delete(db.routineLogs)..where((l) => l.routineItemId.equals(id)))
          .go();
      removed =
          await (db.delete(db.routineItems)..where((t) => t.id.equals(id))).go();
    });
    return removed;
  }

  Future<int> purgeTrashedRoutinesBefore(DateTime cutoff) {
    return db.transaction(() async {
      final rows = await (db.selectOnly(db.routineItems)..addColumns([db.routineItems.id])
        ..where(db.routineItems.trashedAt.isNotNull() & db.routineItems.trashedAt.isSmallerThanValue(cutoff))).get();
      final ids = rows.map((row) => row.read(db.routineItems.id)!).toList();
      if (ids.isEmpty) return 0;
      await (db.delete(db.routineLogs)..where((t) => t.routineItemId.isIn(ids))).go();
      return (db.delete(db.routineItems)..where((t) => t.id.isIn(ids))).go();
    });
  }

  Future<void> replaceManualOrder(List<int> orderedIds) async {
    await db.transaction(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        await (db.update(db.routineItems)
              ..where((t) => t.id.equals(orderedIds[index])))
            .write(RoutineItemsCompanion(manualOrder: Value(index)));
      }
    });
  }

  Future<RoutineItem?> getRoutineById(int id) {
    return (db.select(db.routineItems)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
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
    await db.transaction(() async {
    final routine = await getRoutineById(routineId);
    if (routine == null) {
      return;
    }

    final normalizedDate = normalizeRoutineDate(date);
    if (!isRoutineScheduledOnDate(routine, normalizedDate)) {
      return;
    }

    final dayKey = routineDayKey(normalizedDate);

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
    });
  }

  Future<int> _nextManualOrder() async {
    final maxExpr = db.routineItems.manualOrder.max();
    final row = await (db.selectOnly(db.routineItems)..addColumns([maxExpr]))
        .getSingle();
    final maxValue = row.read(maxExpr);
    return (maxValue ?? -1) + 1;
  }
}
