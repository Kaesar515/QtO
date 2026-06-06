import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';

void main() {
  test('routine_items table exposes trashed_at for soft delete', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());

    final rows = await db.customSelect(
      "PRAGMA table_info(routine_items)",
    ).get();
    final names = rows.map((row) => row.read<String>('name')).toSet();
    expect(names, contains('trashed_at'));
  });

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

  group('RoutinesRepository trash', () {
    late AppDatabase db;
    late RoutinesRepository routinesRepository;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      routinesRepository = RoutinesRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('deleteRoutine moves routine to trash and preserves logs', () async {
      final routineId = await routinesRepository.addRoutine(title: 'Stretch');
      await db.into(db.routineLogs).insert(
            RoutineLogsCompanion.insert(
              routineItemId: routineId,
              dayKey: '2026-06-04',
              completed: const Value(true),
            ),
          );

      final deleted = await routinesRepository.deleteRoutine(routineId);

      final active = await routinesRepository.watchAllActiveRoutines().first;
      final trashed = await routinesRepository.watchTrashedRoutines().first;
      final logs = await (db.select(db.routineLogs)
            ..where((t) => t.routineItemId.equals(routineId)))
          .get();

      expect(deleted, 1);
      expect(active.map((item) => item.id), isNot(contains(routineId)));
      expect(trashed.map((item) => item.id), contains(routineId));
      expect(logs, hasLength(1));
    });

    test('restoreRoutineFromTrash preserves archived state', () async {
      final routineId = await routinesRepository.addRoutine(title: 'Read');
      await routinesRepository.archiveRoutine(routineId);
      await routinesRepository.deleteRoutine(routineId);

      await routinesRepository.restoreRoutineFromTrash(routineId);

      final active = await routinesRepository.watchAllActiveRoutines().first;
      final archived = await routinesRepository.watchArchivedRoutines().first;
      expect(active.map((item) => item.id), isNot(contains(routineId)));
      expect(archived.map((item) => item.id), contains(routineId));
    });

    test('permanentlyDeleteRoutine removes routine and logs', () async {
      final routineId = await routinesRepository.addRoutine(title: 'Medicine');
      await db.into(db.routineLogs).insert(
            RoutineLogsCompanion.insert(
              routineItemId: routineId,
              dayKey: '2026-06-04',
            ),
          );
      await routinesRepository.deleteRoutine(routineId);

      final removed =
          await routinesRepository.permanentlyDeleteRoutine(routineId);

      final routine = await routinesRepository.getRoutineById(routineId);
      final logs = await (db.select(db.routineLogs)
            ..where((t) => t.routineItemId.equals(routineId)))
          .get();
      expect(removed, 1);
      expect(routine, isNull);
      expect(logs, isEmpty);
    });
  });
}
