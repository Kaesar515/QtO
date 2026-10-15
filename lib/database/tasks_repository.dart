import 'package:mind_flow/domain/calendar_date.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final tasksRepositoryProvider = Provider<TasksRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return TasksRepository(db);
});

class TasksRepository {
  final AppDatabase db;
  TasksRepository(this.db);

  Stream<List<Task>> watchAllTasks() {
    return _orderedActiveTasksQuery().watch();
  }

  Stream<Set<String>> watchTaskDayKeys() {
    return watchAllTasks().map((tasks) {
      final dayKeys = <String>{};
      for (final task in tasks) {
        final dueAt = task.dueAt;
        if (dueAt == null) continue;
        dayKeys.add(_dayKey(dueAt));
      }
      return dayKeys;
    });
  }

  Stream<List<Task>> watchArchivedTasks() {
    return (db.select(db.tasks)
          ..where((t) => t.archivedAt.isNotNull() & t.trashedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.archivedAt),
            (t) => OrderingTerm.asc(t.dueAt),
            (t) => OrderingTerm.asc(t.title),
          ]))
        .watch();
  }

  Stream<List<Task>> watchTrashedTasks() {
    return (db.select(db.tasks)
          ..where((t) => t.trashedAt.isNotNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.trashedAt),
            (t) => OrderingTerm.asc(t.title),
          ]))
        .watch();
  }

  Stream<List<Task>> watchTodayTasks(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.shiftCalendarDays(1);
    final includeWeekPlacement = _isInCurrentWeek(date);

    return (_orderedActiveTasksQuery()
          ..where(
            (t) =>
                t.placement.equals(TaskPlacement.today.value) |
                (includeWeekPlacement
                    ? t.placement.equals(TaskPlacement.week.value)
                    : const Constant<bool>(false)) |
                (t.sourceNoteId.isNotNull() &
                    t.placement.equals(TaskPlacement.backlog.value) &
                    t.dueAt.isNull()) |
                (t.dueAt.isBiggerOrEqualValue(startOfDay) & t.dueAt.isSmallerThanValue(endOfDay)),
          ))
        .watch();
  }

  Stream<List<Task>> watchWeekTasks(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final startOfWeek =
        normalized.shiftCalendarDays(-(normalized.weekday - 1));
    final endOfWeek = startOfWeek.shiftCalendarDays(7);

    return (_orderedActiveTasksQuery()
          ..where(
            (t) =>
                t.placement.equals(TaskPlacement.week.value) |
                (t.dueAt.isBiggerOrEqualValue(startOfWeek) & t.dueAt.isSmallerThanValue(endOfWeek)),
          ))
        .watch();
  }

  Stream<List<Task>> watchTasksByDate(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.shiftCalendarDays(1);
    final includeWeekPlacement = _isInCurrentWeek(date);

    return (_orderedActiveTasksQuery()
          ..where(
            (t) =>
                (t.dueAt.isBiggerOrEqualValue(startOfDay) & t.dueAt.isSmallerThanValue(endOfDay)) |
                (includeWeekPlacement
                    ? t.placement.equals(TaskPlacement.week.value)
                    : const Constant<bool>(false)),
          ))
        .watch();
  }

  Future<int> addTask({
    int? sourceNoteId,
    required String title,
    String? details,
    DateTime? dueAt,
    DateTime? reminderAt,
    String status = 'pending',
    String? category,
    TaskPlacement? placement,
    TaskPriority priority = TaskPriority.important,
  }) async {
    final resolvedPlacement =
        placement ?? TaskPlacement.fromValue(null, dueAt: dueAt);
    final resolvedDueAt = _resolvedDueAtForPlacement(
      dueAt: dueAt,
      placement: resolvedPlacement,
    );
    final resolvedReminderAt = _resolvedReminderAtForPlacement(
      reminderAt: reminderAt,
      dueAt: resolvedDueAt,
      placement: resolvedPlacement,
    );
    final resolvedOrder = await _nextManualOrder();
    return db.into(db.tasks).insert(TasksCompanion.insert(
          sourceNoteId: Value(sourceNoteId),
          title: title,
          details: Value(details),
          dueAt: Value(resolvedDueAt),
          reminderAt: Value(resolvedReminderAt),
          status: Value(status),
          category: Value(category),
          placement: Value(resolvedPlacement.value),
          priority: Value(priority.value),
          manualOrder: Value(resolvedOrder),
        ));
  }

  Future<Task?> getTaskById(int id) {
    return (db.select(db.tasks)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<bool> updateTask(Task task) {
    return db.update(db.tasks).replace(task);
  }

  Future<bool> archiveTask(int id) async {
    final task = await getTaskById(id);
    if (task == null) return false;
    return updateTask(task.copyWith(archivedAt: Value(DateTime.now())));
  }

  Future<bool> restoreTask(int id) async {
    final task = await getTaskById(id);
    if (task == null) return false;
    return updateTask(task.copyWith(archivedAt: const Value(null)));
  }

  Future<bool> rescheduleTask(
    int id, {
    required DateTime? dueAt,
    TaskPlacement? placement,
  }) async {
    final task = await getTaskById(id);
    if (task == null) return false;
    final resolvedPlacement =
        placement ?? TaskPlacement.fromValue(task.placement, dueAt: dueAt);
    final resolvedDueAt = _resolvedDueAtForPlacement(
      dueAt: dueAt,
      placement: resolvedPlacement,
    );
    return updateTask(
      task.copyWith(
        dueAt: Value(resolvedDueAt),
        reminderAt: Value(
          _rescheduledReminderAt(task: task, newDueAt: resolvedDueAt),
        ),
        placement: resolvedPlacement.value,
      ),
    );
  }

  Future<int> carryForwardUnfinishedTodayTasks({DateTime? now}) async {
    final referenceNow = now ?? DateTime.now();
    final startOfToday = _normalizeDay(referenceNow);
    final staleTodayTasks = await (db.select(db.tasks)
          ..where(
            (t) =>
                t.archivedAt.isNull() &
                t.trashedAt.isNull() &
                t.placement.equals(TaskPlacement.today.value) &
                t.dueAt.isSmallerThanValue(startOfToday),
          ))
        .get();

    final tasksToCarry = staleTodayTasks
        .where((task) => task.status.trim().toLowerCase() != 'completed')
        .toList(growable: false);
    if (tasksToCarry.isEmpty) {
      return 0;
    }

    await db.transaction(() async {
      for (final task in tasksToCarry) {
        final currentDueAt = task.dueAt;
        if (currentDueAt == null) {
          continue;
        }
        final shiftedDueAt = _shiftDatePreservingTimeOfDay(
          currentDueAt,
          targetDay: startOfToday,
        );
        await (db.update(db.tasks)..where((t) => t.id.equals(task.id))).write(
          TasksCompanion(
            dueAt: Value(shiftedDueAt),
            reminderAt: Value(
              _rescheduledReminderAt(task: task, newDueAt: shiftedDueAt),
            ),
          ),
        );
      }
    });

    return tasksToCarry.length;
  }

  Future<void> replaceManualOrder(List<int> orderedIds) async {
    await db.transaction(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        await (db.update(db.tasks)..where((t) => t.id.equals(orderedIds[index])))
            .write(TasksCompanion(manualOrder: Value(index)));
      }
    });
  }

  Future<int> deleteTask(int id) => moveTaskToTrash(id);

  Future<int> moveTaskToTrash(int id, {DateTime? now}) async {
    final timestamp = now ?? DateTime.now();
    return (db.update(db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        trashedAt: Value(timestamp),
      ),
    );
  }

  Future<bool> restoreTaskFromTrash(int id) async {
    final updated = await (db.update(db.tasks)..where((t) => t.id.equals(id)))
        .write(const TasksCompanion(trashedAt: Value(null)));
    return updated > 0;
  }

  Future<int> permanentlyDeleteTask(int id) {
    return (db.delete(db.tasks)..where((t) => t.id.equals(id))).go();
  }

  Future<int> purgeTrashedTasksBefore(DateTime cutoff) {
    return (db.delete(db.tasks)
          ..where(
            (t) =>
                t.trashedAt.isNotNull() &
                t.trashedAt.isSmallerThanValue(cutoff),
          ))
        .go();
  }

  SimpleSelectStatement<$TasksTable, Task> _orderedActiveTasksQuery() {
    return db.select(db.tasks)
      ..where((t) => t.archivedAt.isNull() & t.trashedAt.isNull())
      ..orderBy(_defaultOrderingTerms);
  }

  List<OrderingTerm Function($TasksTable)> get _defaultOrderingTerms => [
        (t) => OrderingTerm.asc(t.manualOrder),
        (t) => OrderingTerm.asc(t.dueAt),
        (t) => OrderingTerm.asc(t.title),
      ];

  Future<int> _nextManualOrder() async {
    final maxExpr = db.tasks.manualOrder.max();
    final row =
        await (db.selectOnly(db.tasks)..addColumns([maxExpr])).getSingle();
    final maxValue = row.read(maxExpr);
    return (maxValue ?? -1) + 1;
  }

  DateTime? _resolvedDueAtForPlacement({
    required DateTime? dueAt,
    required TaskPlacement placement,
  }) {
    if (placement == TaskPlacement.week || placement == TaskPlacement.backlog) {
      return null;
    }
    return dueAt;
  }

  DateTime? _resolvedReminderAtForPlacement({
    required DateTime? reminderAt,
    required DateTime? dueAt,
    required TaskPlacement placement,
  }) {
    if (reminderAt == null) {
      return null;
    }
    if (dueAt == null) {
      return reminderAt;
    }
    return reminderAt.isAfter(dueAt) ? dueAt : reminderAt;
  }

  DateTime? _rescheduledReminderAt({
    required Task task,
    required DateTime? newDueAt,
  }) {
    final currentReminderAt = task.reminderAt;
    if (currentReminderAt == null || newDueAt == null) {
      return null;
    }

    final currentDueAt = task.dueAt;
    if (currentDueAt == null) {
      return DateTime(
        newDueAt.year,
        newDueAt.month,
        newDueAt.day,
        currentReminderAt.hour,
        currentReminderAt.minute,
      );
    }

    final offset = currentDueAt.difference(currentReminderAt);
    final shiftedReminderAt = newDueAt.subtract(offset);
    return shiftedReminderAt.isAfter(newDueAt) ? newDueAt : shiftedReminderAt;
  }

  DateTime _shiftDatePreservingTimeOfDay(
    DateTime value, {
    required DateTime targetDay,
  }) {
    return DateTime(
      targetDay.year,
      targetDay.month,
      targetDay.day,
      value.hour,
      value.minute,
      value.second,
      value.millisecond,
      value.microsecond,
    );
  }

  DateTime _normalizeDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _isInCurrentWeek(DateTime date) {
    final normalized = _normalizeDay(date);
    final today = _normalizeDay(DateTime.now());
    final startOfCurrentWeek =
        today.shiftCalendarDays(-(today.weekday - 1));
    final endOfCurrentWeek = startOfCurrentWeek.shiftCalendarDays(7);
    return !normalized.isBefore(startOfCurrentWeek) &&
        normalized.isBefore(endOfCurrentWeek);
  }

  String _dayKey(DateTime date) {
    final normalized = _normalizeDay(date);
    return '${normalized.year.toString().padLeft(4, '0')}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
  }
}
