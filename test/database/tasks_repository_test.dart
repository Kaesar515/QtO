import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/tasks_repository.dart';

void main() {
  test('tasks table exposes trashed_at for soft delete', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());

    final rows = await db.customSelect(
      "PRAGMA table_info(tasks)",
    ).get();
    final names = rows.map((row) => row.read<String>('name')).toSet();
    expect(names, contains('trashed_at'));
  });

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

  group('TasksRepository trash', () {
    late AppDatabase db;
    late TasksRepository repository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = TasksRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('deleteTask moves task to trash and hides it from active tasks',
        () async {
      final taskId = await repository.addTask(title: 'Pay rent');

      final deleted = await repository.deleteTask(taskId);

      final active = await repository.watchAllTasks().first;
      final trashed = await repository.watchTrashedTasks().first;
      final task = await repository.getTaskById(taskId);

      expect(deleted, 1);
      expect(active.map((item) => item.id), isNot(contains(taskId)));
      expect(trashed.map((item) => item.id), contains(taskId));
      expect(task!.trashedAt, isNotNull);
    });

    test('restoreTaskFromTrash restores active task without changing content',
        () async {
      final taskId = await repository.addTask(
        title: 'Call pharmacy',
        details: 'Ask about refill',
      );
      await repository.deleteTask(taskId);

      final restored = await repository.restoreTaskFromTrash(taskId);

      final active = await repository.watchAllTasks().first;
      final task = await repository.getTaskById(taskId);
      expect(restored, isTrue);
      expect(active.map((item) => item.id), contains(taskId));
      expect(task!.title, 'Call pharmacy');
      expect(task.details, 'Ask about refill');
      expect(task.trashedAt, isNull);
    });

    test('restoreTaskFromTrash preserves archived state', () async {
      final taskId = await repository.addTask(title: 'Archived task');
      await repository.archiveTask(taskId);
      await repository.deleteTask(taskId);

      await repository.restoreTaskFromTrash(taskId);

      final active = await repository.watchAllTasks().first;
      final archived = await repository.watchArchivedTasks().first;
      expect(active.map((item) => item.id), isNot(contains(taskId)));
      expect(archived.map((item) => item.id), contains(taskId));
    });

    test('permanentlyDeleteTask removes the row', () async {
      final taskId = await repository.addTask(title: 'Remove forever');
      await repository.deleteTask(taskId);

      final removed = await repository.permanentlyDeleteTask(taskId);

      expect(removed, 1);
      expect(await repository.getTaskById(taskId), isNull);
    });
  });
}
