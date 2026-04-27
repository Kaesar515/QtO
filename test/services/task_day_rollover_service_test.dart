import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/services/task_day_rollover_service.dart';

class _FakeTasksRepository extends TasksRepository {
  _FakeTasksRepository(super.db);

  int carryForwardCalls = 0;
  DateTime? lastNow;

  @override
  Future<int> carryForwardUnfinishedTodayTasks({DateTime? now}) async {
    carryForwardCalls += 1;
    lastNow = now;
    return 0;
  }
}

void main() {
  group('TaskDayRolloverService', () {
    late AppDatabase db;
    late _FakeTasksRepository repository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repository = _FakeTasksRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('runs on initialize and app resume', () async {
      final service = TaskDayRolloverService(
        tasksRepository: repository,
        enableMidnightTimer: false,
        clock: () => DateTime(2026, 4, 23, 9),
      );

      await service.initialize();
      await service.handleAppResumed();
      service.dispose();

      expect(repository.carryForwardCalls, 2);
      expect(repository.lastNow, DateTime(2026, 4, 23, 9));
    });
  });
}
