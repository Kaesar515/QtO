import 'package:drift/native.dart';
import 'package:drift/drift.dart';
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

    test('routine items persist a dedicated scheduled time column', () async {
      final routineId = await routinesRepository.addRoutine(title: 'Stretch');

      await db.customStatement(
        'UPDATE routine_items SET scheduled_minutes = ? WHERE id = ?',
        <Object>[10 * 60, routineId],
      );

      final row = await db.customSelect(
        'SELECT scheduled_minutes FROM routine_items WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(routineId)],
      ).getSingle();

      expect(row.read<int?>('scheduled_minutes'), 10 * 60);
    });
  });
}
