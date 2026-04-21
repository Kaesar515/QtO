import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/platform/reminder_notification_service.dart';

void main() {
  group('ReminderNotificationService', () {
    late AppDatabase db;
    late TasksRepository tasksRepository;
    late RoutinesRepository routinesRepository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      tasksRepository = TasksRepository(db);
      routinesRepository = RoutinesRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('builds schedules for future task reminders and repeating routines',
        () async {
      final now = DateTime(2026, 3, 24, 10, 0);

      await tasksRepository.addTask(
        title: 'Future task',
        dueAt: now.add(const Duration(hours: 2)),
        reminderAt: now.add(const Duration(hours: 1)),
      );
      await tasksRepository.addTask(
        title: 'Completed task',
        dueAt: now.add(const Duration(hours: 2)),
        reminderAt: now.add(const Duration(minutes: 30)),
        status: 'completed',
      );
      await routinesRepository.addRoutine(
        title: 'Stretch',
        repeatPattern: 'daily',
        reminderMinutes: 8 * 60,
      );
      await routinesRepository.addRoutine(
        title: 'Study',
        repeatPattern: 'weekdays',
        reminderMinutes: 18 * 60,
      );

      final tasks = await tasksRepository.watchAllTasks().first;
      final routines = await routinesRepository.watchAllActiveRoutines().first;
      final schedules = ReminderNotificationService.buildSchedules(
        tasks: tasks,
        routines: routines,
        now: now,
      );

      expect(
        schedules.where((item) => item.routeType == 'task').map((item) => item.id),
        contains('task_1'),
      );
      expect(
        schedules.where((item) => item.routeType == 'task'),
        hasLength(1),
      );
      expect(
        schedules.where((item) => item.routeType == 'routine'),
        hasLength(6),
      );
    });
  });
}
