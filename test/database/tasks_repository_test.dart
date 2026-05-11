import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/tasks_repository.dart';

void main() {
  group('TasksRepository carryForwardUnfinishedTodayTasks', () {
    late AppDatabase db;
    late TasksRepository repository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = TasksRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('moves unfinished today tasks to the new day and keeps time', () async {
      final taskId = await repository.addTask(
        title: 'Call supplier',
        dueAt: DateTime(2026, 4, 22, 14, 15),
        reminderAt: DateTime(2026, 4, 22, 13, 45),
        placement: TaskPlacement.today,
      );

      final movedCount = await repository.carryForwardUnfinishedTodayTasks(
        now: DateTime(2026, 4, 23, 8, 30),
      );
      final task = await repository.getTaskById(taskId);

      expect(movedCount, 1);
      expect(task, isNotNull);
      expect(task!.dueAt, DateTime(2026, 4, 23, 14, 15));
      expect(task.reminderAt, DateTime(2026, 4, 23, 13, 45));
      expect(task.placement, TaskPlacement.today.value);
    });

    test('does not move completed today tasks', () async {
      final taskId = await repository.addTask(
        title: 'Already done',
        dueAt: DateTime(2026, 4, 22, 9),
        placement: TaskPlacement.today,
        status: 'completed',
      );

      final movedCount = await repository.carryForwardUnfinishedTodayTasks(
        now: DateTime(2026, 4, 23, 8, 30),
      );
      final task = await repository.getTaskById(taskId);

      expect(movedCount, 0);
      expect(task, isNotNull);
      expect(task!.dueAt, DateTime(2026, 4, 22, 9));
    });

    test('does not move explicitly scheduled tasks', () async {
      final taskId = await repository.addTask(
        title: 'Hard scheduled task',
        dueAt: DateTime(2026, 4, 22, 16),
        placement: TaskPlacement.scheduled,
      );

      final movedCount = await repository.carryForwardUnfinishedTodayTasks(
        now: DateTime(2026, 4, 23, 8, 30),
      );
      final task = await repository.getTaskById(taskId);

      expect(movedCount, 0);
      expect(task, isNotNull);
      expect(task!.dueAt, DateTime(2026, 4, 22, 16));
      expect(task.placement, TaskPlacement.scheduled.value);
    });

    test('does not invent due dates for today tasks without a due time', () async {
      final taskId = await repository.addTask(
        title: 'Loose today task',
        placement: TaskPlacement.today,
      );

      final movedCount = await repository.carryForwardUnfinishedTodayTasks(
        now: DateTime(2026, 4, 23, 8, 30),
      );
      final task = await repository.getTaskById(taskId);

      expect(movedCount, 0);
      expect(task, isNotNull);
      expect(task!.dueAt, isNull);
      expect(task.reminderAt, isNull);
    });
  });

  group('TasksRepository weekly placement visibility', () {
    late AppDatabase db;
    late TasksRepository repository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = TasksRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('watchTodayTasks includes week-placement tasks for dates in the current week',
        () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      await repository.addTask(
        title: 'Weekly focus',
        placement: TaskPlacement.week,
      );

      final tasks = await repository.watchTodayTasks(today).first;

      expect(tasks.map((task) => task.title), contains('Weekly focus'));
    });

    test('watchTasksByDate excludes week-placement tasks outside the current week',
        () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final nextWeek = today.add(const Duration(days: 8));

      await repository.addTask(
        title: 'Weekly focus',
        placement: TaskPlacement.week,
      );

      final tasks = await repository.watchTasksByDate(nextWeek).first;

      expect(tasks.map((task) => task.title), isNot(contains('Weekly focus')));
    });
  });
}
