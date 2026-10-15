import 'package:mind_flow/domain/calendar_date.dart';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return StatsRepository(db);
});

class RoutineStreak {
  const RoutineStreak({
    required this.title,
    required this.streakDays,
    required this.scheduleSummary,
    required this.completionRate,
  });

  final String title;
  final int streakDays;
  final String scheduleSummary;
  final double completionRate;
}

class TodayTasksSummary {
  const TodayTasksSummary(this.pending, this.completed);

  final int pending;
  final int completed;

  int get total => pending + completed;
}

class CompletionWindowSummary {
  const CompletionWindowSummary({
    required this.completed,
    required this.expected,
    required this.label,
  });

  final int completed;
  final int expected;
  final String label;

  double get rate => expected == 0 ? 0 : completed / expected;
}

class RoutineHeatmapCell {
  const RoutineHeatmapCell({
    required this.date,
    required this.completed,
    required this.expected,
  });

  final DateTime date;
  final int completed;
  final int expected;

  double get ratio => expected == 0 ? 0 : completed / expected;
}

class TaskProductivitySummary {
  const TaskProductivitySummary({
    required this.completed,
    required this.total,
    required this.overdue,
  });

  final int completed;
  final int total;
  final int overdue;

  double get rate => total == 0 ? 0 : completed / total;
}

class RoutineInsightLine {
  const RoutineInsightLine({
    required this.kind,
    this.routineTitle,
    this.weekday,
    this.percent,
  });

  final RoutineInsightKind kind;
  final String? routineTitle;
  final int? weekday;
  final int? percent;
}

enum RoutineInsightKind {
  mostConsistentRoutine,
  strongestRoutineDay,
  weakestRoutineDay,
  empty,
}

class PersonalScoreSummary {
  const PersonalScoreSummary({
    required this.score,
    required this.routineRate,
    required this.taskRate,
    required this.tasksCompletedToday,
  });

  final int score;
  final int routineRate;
  final int taskRate;
  final int tasksCompletedToday;
}

class StatsDashboardData {
  const StatsDashboardData({
    required this.totalNotes,
    required this.notesThisWeek,
    required this.todayTasks,
    required this.totalTasksCompleted,
    required this.weeklyTaskCompletionRate,
    required this.topRoutineStreaks,
    required this.routine7Day,
    required this.routine30Day,
    required this.weeklyRoutineProgress,
    required this.heatmap,
    required this.weeklyTaskProductivity,
    required this.insights,
    required this.personalScore,
  });

  final int totalNotes;
  final int notesThisWeek;
  final TodayTasksSummary todayTasks;
  final int totalTasksCompleted;
  final double weeklyTaskCompletionRate;
  final List<RoutineStreak> topRoutineStreaks;
  final CompletionWindowSummary routine7Day;
  final CompletionWindowSummary routine30Day;
  final CompletionWindowSummary weeklyRoutineProgress;
  final List<RoutineHeatmapCell> heatmap;
  final TaskProductivitySummary weeklyTaskProductivity;
  final List<RoutineInsightLine> insights;
  final PersonalScoreSummary? personalScore;
}

class StatsRepository {
  StatsRepository(this.db);

  final AppDatabase db;

  Stream<int> watchDashboardChanges() {
    var revision = 0;
    return db.customSelect('SELECT 1', readsFrom: {
      db.notes, db.tasks, db.routineItems, db.routineLogs,
    }).watch().map((_) => ++revision);
  }

  Future<int> totalNotesCount() async {
    final rows = await (db.select(db.notes)
          ..where((t) => t.isArchived.equals(false) & t.trashedAt.isNull()))
        .get();
    return rows.length;
  }

  Future<int> notesThisWeek() async {
    final now = DateTime.now();
    final startOfWeek = _startOfWeek(now);
    final rows = await (db.select(db.notes)
          ..where((t) => t.createdAt.isBiggerOrEqualValue(startOfWeek) & t.trashedAt.isNull()))
        .get();
    return rows.length;
  }

  Future<double> getWeeklyTaskCompletionRate() async {
    final summary = await _loadTaskProductivitySummary();
    return summary.rate;
  }

  Future<TodayTasksSummary> todayTasksSummary() async {
    final tasks = await _loadActiveTasks();
    final today = _startOfDay(DateTime.now());
    final tomorrow = today.shiftCalendarDays(1);
    final todayTasks = tasks.where((task) {
      final dueAt = task.dueAt;
      if (dueAt == null) {
        return task.placement == 'today';
      }
      return !dueAt.isBefore(today) && dueAt.isBefore(tomorrow);
    }).toList(growable: false);

    final completed = todayTasks.where((task) => task.status == 'completed').length;
    return TodayTasksSummary(todayTasks.length - completed, completed);
  }

  Future<int> totalTasksCompleted() async {
    final rows = await (db.select(db.tasks)
          ..where((t) =>
              t.archivedAt.isNull() & t.trashedAt.isNull() & t.status.equals('completed')))
        .get();
    return rows.length;
  }

  Future<List<RoutineStreak>> getTopRoutineStreaks() async {
    final model = await _loadRoutineStatsModel();
    return model.topStreaks;
  }

  Future<StatsDashboardData> getDashboardData({
    bool includePersonalScore = false,
  }) async {
    final totalNotes = await totalNotesCount();
    final weekNotes = await notesThisWeek();
    final todayTasks = await todayTasksSummary();
    final totalDone = await totalTasksCompleted();
    final routineModel = await _loadRoutineStatsModel();
    final taskSummary = await _loadTaskProductivitySummary();

    final personalScore = includePersonalScore
        ? _buildPersonalScore(
            routineWindow: routineModel.last7Days,
            taskSummary: taskSummary,
            todayTasks: todayTasks,
          )
        : null;

    return StatsDashboardData(
      totalNotes: totalNotes,
      notesThisWeek: weekNotes,
      todayTasks: todayTasks,
      totalTasksCompleted: totalDone,
      weeklyTaskCompletionRate: taskSummary.rate,
      topRoutineStreaks: routineModel.topStreaks,
      routine7Day: routineModel.last7Days,
      routine30Day: routineModel.last30Days,
      weeklyRoutineProgress: routineModel.currentWeek,
      heatmap: routineModel.heatmap,
      weeklyTaskProductivity: taskSummary,
      insights: routineModel.insights,
      personalScore: personalScore,
    );
  }

  Future<List<Task>> _loadActiveTasks() {
    return (db.select(db.tasks)..where((t) => t.archivedAt.isNull() & t.trashedAt.isNull())).get();
  }

  Future<TaskProductivitySummary> _loadTaskProductivitySummary() async {
    final tasks = await _loadActiveTasks();
    final now = DateTime.now();
    final today = _startOfDay(now);
    final startOfWeek = _startOfWeek(now);
    final endOfWeek = startOfWeek.shiftCalendarDays(7);

    final weeklyTasks = tasks.where((task) {
      final dueAt = task.dueAt;
      return dueAt != null &&
          !dueAt.isBefore(startOfWeek) &&
          dueAt.isBefore(endOfWeek);
    }).toList(growable: false);

    final weeklyCompleted =
        weeklyTasks.where((task) => task.status == 'completed').length;
    final overdue = tasks.where((task) {
      final dueAt = task.dueAt;
      return dueAt != null &&
          dueAt.isBefore(today) &&
          task.status != 'completed';
    }).length;

    return TaskProductivitySummary(
      completed: weeklyCompleted,
      total: weeklyTasks.length,
      overdue: overdue,
    );
  }

  Future<_RoutineStatsModel> _loadRoutineStatsModel() async {
    final routines = await (db.select(db.routineItems)
          ..where((t) => t.archived.equals(false) & t.trashedAt.isNull()))
        .get();
    if (routines.isEmpty) {
      return _RoutineStatsModel.empty;
    }

    final completedLogs = await (db.select(db.routineLogs)
          ..where((t) => t.completed.equals(true)))
        .get();

    final logsByRoutine = <int, Set<String>>{};
    for (final log in completedLogs) {
      logsByRoutine.putIfAbsent(log.routineItemId, () => <String>{}).add(log.dayKey);
    }

    final now = _startOfDay(DateTime.now());
    final startOfWeek = _startOfWeek(now);
    final start7 = now.shiftCalendarDays(-(6));
    final start30 = now.shiftCalendarDays(-(29));
    final heatmapStart = now.shiftCalendarDays(-(27));

    final heatmapCompleted = <String, int>{};
    final heatmapExpected = <String, int>{};
    final weekdayCompleted = List<int>.filled(7, 0);
    final weekdayExpected = List<int>.filled(7, 0);

    var completed7 = 0;
    var expected7 = 0;
    var completed30 = 0;
    var expected30 = 0;
    var weeklyCompleted = 0;
    var weeklyExpected = 0;

    final streaks = <RoutineStreak>[];
    final routineRates = <_RoutineRateSummary>[];

    for (final routine in routines) {
      final completedDayKeys = logsByRoutine[routine.id] ?? <String>{};
      final streak = calculateRoutineStreak(
        routine,
        completedDayKeys,
        anchorDate: now,
      );
      final scheduleSummary = formatRoutineScheduleSummary(routine);

      final routineCompleted7 = countRoutineCompletedScheduledDays(
        routine,
        completedDayKeys,
        start7,
        now,
      );
      final routineExpected7 = countRoutineScheduledDays(routine, start7, now);
      final routineCompleted30 = countRoutineCompletedScheduledDays(
        routine,
        completedDayKeys,
        start30,
        now,
      );
      final routineExpected30 = countRoutineScheduledDays(routine, start30, now);
      final routineWeeklyCompleted = countRoutineCompletedScheduledDays(
        routine,
        completedDayKeys,
        startOfWeek,
        now,
      );
      final routineWeeklyExpected =
          countRoutineScheduledDays(routine, startOfWeek, now);

      completed7 += routineCompleted7;
      expected7 += routineExpected7;
      completed30 += routineCompleted30;
      expected30 += routineExpected30;
      weeklyCompleted += routineWeeklyCompleted;
      weeklyExpected += routineWeeklyExpected;

      final completionRate = routineExpected30 == 0
          ? 0.0
          : routineCompleted30 / routineExpected30;
      streaks.add(
        RoutineStreak(
          title: routine.title,
          streakDays: streak,
          scheduleSummary: scheduleSummary,
          completionRate: completionRate,
        ),
      );
      routineRates.add(
        _RoutineRateSummary(
          title: routine.title,
          completionRate: completionRate,
          expected: routineExpected30,
        ),
      );

      for (var cursor = start30;
          !cursor.isAfter(now);
          cursor = cursor.shiftCalendarDays(1)) {
        if (!isRoutineScheduledOnDate(routine, cursor)) {
          continue;
        }
        weekdayExpected[cursor.weekday - 1]++;
        if (completedDayKeys.contains(routineDayKey(cursor))) {
          weekdayCompleted[cursor.weekday - 1]++;
        }
      }

      for (var cursor = heatmapStart;
          !cursor.isAfter(now);
          cursor = cursor.shiftCalendarDays(1)) {
        if (!isRoutineScheduledOnDate(routine, cursor)) {
          continue;
        }
        final dayKey = routineDayKey(cursor);
        heatmapExpected.update(dayKey, (value) => value + 1, ifAbsent: () => 1);
        if (completedDayKeys.contains(dayKey)) {
          heatmapCompleted.update(dayKey, (value) => value + 1, ifAbsent: () => 1);
        }
      }
    }

    streaks.sort((a, b) => b.streakDays.compareTo(a.streakDays));

    final heatmap = <RoutineHeatmapCell>[
      for (var cursor = heatmapStart;
          !cursor.isAfter(now);
          cursor = cursor.shiftCalendarDays(1))
        RoutineHeatmapCell(
          date: cursor,
          completed: heatmapCompleted[routineDayKey(cursor)] ?? 0,
          expected: heatmapExpected[routineDayKey(cursor)] ?? 0,
        ),
    ];

    return _RoutineStatsModel(
      topStreaks: streaks,
      last7Days: CompletionWindowSummary(
        completed: completed7,
        expected: expected7,
        label: 'Last 7 days',
      ),
      last30Days: CompletionWindowSummary(
        completed: completed30,
        expected: expected30,
        label: 'Last 30 days',
      ),
      currentWeek: CompletionWindowSummary(
        completed: weeklyCompleted,
        expected: weeklyExpected,
        label: 'This week',
      ),
      heatmap: heatmap,
      insights: _buildRoutineInsights(
        routineRates,
        weekdayCompleted,
        weekdayExpected,
      ),
    );
  }

  List<RoutineInsightLine> _buildRoutineInsights(
    List<_RoutineRateSummary> routineRates,
    List<int> weekdayCompleted,
    List<int> weekdayExpected,
  ) {
    final insights = <RoutineInsightLine>[];
    final eligibleRoutines =
        routineRates.where((entry) => entry.expected > 0).toList(growable: false);
    if (eligibleRoutines.isNotEmpty) {
      eligibleRoutines.sort(
        (a, b) => b.completionRate.compareTo(a.completionRate),
      );
      final best = eligibleRoutines.first;
      insights.add(
        RoutineInsightLine(
          kind: RoutineInsightKind.mostConsistentRoutine,
          routineTitle: best.title,
          percent: (best.completionRate * 100).round(),
        ),
      );
    }

    final weekdayRates = <_WeekdayRate>[];
    for (var index = 0; index < 7; index++) {
      final expected = weekdayExpected[index];
      if (expected == 0) {
        continue;
      }
      weekdayRates.add(
        _WeekdayRate(
          weekday: index + 1,
          rate: weekdayCompleted[index] / expected,
          expected: expected,
        ),
      );
    }

    if (weekdayRates.isNotEmpty) {
      weekdayRates.sort((a, b) => b.rate.compareTo(a.rate));
      final strongest = weekdayRates.first;
      final weakest = weekdayRates.last;
      insights.add(
        RoutineInsightLine(
          kind: RoutineInsightKind.strongestRoutineDay,
          weekday: strongest.weekday,
          percent: (strongest.rate * 100).round(),
        ),
      );
      insights.add(
        RoutineInsightLine(
          kind: RoutineInsightKind.weakestRoutineDay,
          weekday: weakest.weekday,
          percent: (weakest.rate * 100).round(),
        ),
      );
    }

    if (insights.isEmpty) {
      insights.add(
        const RoutineInsightLine(kind: RoutineInsightKind.empty),
      );
    }
    return insights;
  }

  PersonalScoreSummary _buildPersonalScore({
    required CompletionWindowSummary routineWindow,
    required TaskProductivitySummary taskSummary,
    required TodayTasksSummary todayTasks,
  }) {
    final routineRate = (routineWindow.rate * 100).round();
    final taskRate = (taskSummary.rate * 100).round();
    final score = math.max(
      0,
      math.min(100, ((routineRate * 0.6) + (taskRate * 0.4)).round()),
    );
    return PersonalScoreSummary(
      score: score,
      routineRate: routineRate,
      taskRate: taskRate,
      tasksCompletedToday: todayTasks.completed,
    );
  }

  DateTime _startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime _startOfWeek(DateTime date) {
    final normalized = _startOfDay(date);
    return normalized.shiftCalendarDays(-(normalized.weekday - 1));
  }
}

class _RoutineStatsModel {
  const _RoutineStatsModel({
    required this.topStreaks,
    required this.last7Days,
    required this.last30Days,
    required this.currentWeek,
    required this.heatmap,
    required this.insights,
  });

  static const empty = _RoutineStatsModel(
    topStreaks: <RoutineStreak>[],
    last7Days: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'Last 7 days',
    ),
    last30Days: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'Last 30 days',
    ),
    currentWeek: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'This week',
    ),
    heatmap: <RoutineHeatmapCell>[],
    insights: <RoutineInsightLine>[RoutineInsightLine(kind: RoutineInsightKind.empty)],
  );

  final List<RoutineStreak> topStreaks;
  final CompletionWindowSummary last7Days;
  final CompletionWindowSummary last30Days;
  final CompletionWindowSummary currentWeek;
  final List<RoutineHeatmapCell> heatmap;
  final List<RoutineInsightLine> insights;
}

class _RoutineRateSummary {
  const _RoutineRateSummary({
    required this.title,
    required this.completionRate,
    required this.expected,
  });

  final String title;
  final double completionRate;
  final int expected;
}

class _WeekdayRate {
  const _WeekdayRate({
    required this.weekday,
    required this.rate,
    required this.expected,
  });

  final int weekday;
  final double rate;
  final int expected;
}
