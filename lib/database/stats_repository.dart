import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return StatsRepository(db);
});

class RoutineStreak {
  final String title;
  final int streakDays;
  RoutineStreak(this.title, this.streakDays);
}

class TodayTasksSummary {
  final int pending;
  final int completed;
  TodayTasksSummary(this.pending, this.completed);
  int get total => pending + completed;
}

class StatsRepository {
  final AppDatabase db;
  StatsRepository(this.db);

  // --- Notes ---

  Future<int> totalNotesCount() async {
    final rows = await (db.select(db.notes)
          ..where((t) => t.isArchived.equals(false)))
        .get();
    return rows.length;
  }

  Future<int> notesThisWeek() async {
    final now = DateTime.now();
    final startOfWeek = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final rows = await (db.select(db.notes)
          ..where((t) => t.createdAt.isBiggerOrEqualValue(startOfWeek)))
        .get();
    return rows.length;
  }

  // --- Tasks ---

  Future<double> getWeeklyTaskCompletionRate() async {
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final startOfDate =
        DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);

    final tasks = await (db.select(db.tasks)
          ..where((t) => t.dueAt.isBiggerOrEqualValue(startOfDate)))
        .get();

    if (tasks.isEmpty) return 0.0;
    final completed = tasks.where((t) => t.status == 'completed').length;
    return completed / tasks.length;
  }

  Future<TodayTasksSummary> todayTasksSummary() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    final tasks = await (db.select(db.tasks)
          ..where((t) =>
              t.dueAt.isBiggerOrEqualValue(startOfDay) &
              t.dueAt.isSmallerThanValue(endOfDay)))
        .get();

    final completed = tasks.where((t) => t.status == 'completed').length;
    return TodayTasksSummary(tasks.length - completed, completed);
  }

  Future<int> totalTasksCompleted() async {
    final rows = await (db.select(db.tasks)
          ..where((t) => t.status.equals('completed')))
        .get();
    return rows.length;
  }

  // --- Routines ---

  Future<List<RoutineStreak>> getTopRoutineStreaks() async {
    final routines = await (db.select(db.routineItems)
          ..where((t) => t.archived.equals(false)))
        .get();
    if (routines.isEmpty) return [];

    final logs = await db.select(db.routineLogs).get();

    final logsByRoutine = <int, Set<String>>{};
    for (final log in logs) {
      if (log.completed) {
        logsByRoutine.putIfAbsent(log.routineItemId, () => {}).add(log.dayKey);
      }
    }

    final streaks = <RoutineStreak>[];
    final todayStr = _formatDate(DateTime.now());
    final yesterdayStr =
        _formatDate(DateTime.now().subtract(const Duration(days: 1)));

    for (final routine in routines) {
      final routineLogs = logsByRoutine[routine.id] ?? {};
      int currentStreak = 0;

      if (!routineLogs.contains(todayStr) &&
          !routineLogs.contains(yesterdayStr)) {
        streaks.add(RoutineStreak(routine.title, 0));
        continue;
      }

      var dayToCheck = routineLogs.contains(todayStr)
          ? DateTime.now()
          : DateTime.now().subtract(const Duration(days: 1));

      while (routineLogs.contains(_formatDate(dayToCheck))) {
        currentStreak++;
        dayToCheck = dayToCheck.subtract(const Duration(days: 1));
      }

      streaks.add(RoutineStreak(routine.title, currentStreak));
    }

    streaks.sort((a, b) => b.streakDays.compareTo(a.streakDays));
    return streaks;
  }

  String _formatDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
