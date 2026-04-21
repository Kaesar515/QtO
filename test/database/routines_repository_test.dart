import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';

void main() {
  group('RoutinesRepository manual order', () {
    late AppDatabase db;
    late RoutinesRepository routinesRepository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      routinesRepository = RoutinesRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('active routines follow persisted manual order', () async {
      final firstId = await routinesRepository.addRoutine(title: 'First');
      final secondId = await routinesRepository.addRoutine(title: 'Second');

      await routinesRepository.replaceManualOrder([secondId, firstId]);

      final ordered = await routinesRepository.watchAllActiveRoutines().first;
      expect(ordered.map((item) => item.id).toList(), [secondId, firstId]);
    });

    test('stores reminder minutes on create and update', () async {
      final routineId = await routinesRepository.addRoutine(
        title: 'Medicine',
        reminderMinutes: 8 * 60,
      );

      await routinesRepository.updateRoutine(
        routineId: routineId,
        title: 'Medicine',
        repeatPattern: 'daily',
        reminderMinutes: 9 * 60 + 30,
      );

      final routine = await routinesRepository.getRoutineById(routineId);
      expect(routine?.reminderMinutes, 9 * 60 + 30);
    });
  });
}
