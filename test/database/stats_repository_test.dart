import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/stats_repository.dart';

void main() {
  group('StatsRepository dashboard', () {
    late AppDatabase db;
    late RoutinesRepository routinesRepository;
    late StatsRepository statsRepository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      routinesRepository = RoutinesRepository(db);
      statsRepository = StatsRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('accounts for weekday schedules and overdue tasks', () async {
      final createdAt = DateTime.now().subtract(const Duration(days: 40));
      await db.into(db.routineItems).insert(
            RoutineItemsCompanion.insert(
              title: 'Study German',
              repeatPattern: const Value('weekdays'),
              createdAt: Value(createdAt),
            ),
          );

      final routine = await (db.select(db.routineItems)
            ..where((t) => t.title.equals('Study German')))
          .getSingle();

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekdays = <DateTime>[];
      for (var offset = 0; offset < 7; offset++) {
        final day = today.subtract(Duration(days: offset));
        if (day.weekday <= 5) {
          weekdays.add(day);
        }
      }

      for (final day in weekdays.take(3)) {
        await routinesRepository.toggleRoutineCompletion(routine.id, day, true);
      }

      await db.into(db.tasks).insert(
            TasksCompanion.insert(
              title: 'Old unpaid bill',
              dueAt: Value(today.subtract(const Duration(days: 2))),
            ),
          );
      await db.into(db.tasks).insert(
            TasksCompanion.insert(
              title: 'Finish report',
              dueAt: Value(today.add(const Duration(days: 1))),
              status: const Value('completed'),
            ),
          );

      final dashboard = await statsRepository.getDashboardData();

      expect(dashboard.routine7Day.expected, greaterThan(0));
      expect(dashboard.routine7Day.completed, 3);
      expect(dashboard.weeklyTaskProductivity.overdue, 1);
      expect(dashboard.insights, isNotEmpty);
    });
  });
}
