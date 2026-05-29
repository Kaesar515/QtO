import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/domain/routine_schedule.dart';

void main() {
  group('routine schedule helpers', () {
    test('selected day routine only matches configured weekdays', () {
      final routine = RoutineItem(
        id: 1,
        sourceNoteId: null,
        title: 'Gym',
        details: null,
        repeatPattern: 'selected_days',
        repeatDaysCsv: '1,3,5',
        createdAt: DateTime(2026, 3, 20),
        archived: false,
        manualOrder: 0,
      );

      expect(isRoutineScheduledOnDate(routine, DateTime(2026, 3, 23)), isTrue);
      expect(isRoutineScheduledOnDate(routine, DateTime(2026, 3, 24)), isFalse);
    });

    test('streak logic skips unscheduled days for weekly routines', () {
      final routine = RoutineItem(
        id: 1,
        sourceNoteId: null,
        title: 'Review goals',
        details: null,
        repeatPattern: 'weekly',
        repeatDaysCsv: '1',
        createdAt: DateTime(2026, 3, 1),
        archived: false,
        manualOrder: 0,
      );

      final completedDays = <String>{
        routineDayKey(DateTime(2026, 3, 9)),
        routineDayKey(DateTime(2026, 3, 16)),
        routineDayKey(DateTime(2026, 3, 23)),
      };

      expect(
        calculateRoutineStreak(
          routine,
          completedDays,
          anchorDate: DateTime(2026, 3, 23),
        ),
        3,
      );
    });

    test('schedule summaries localize to the requested language', () {
      final routine = RoutineItem(
        id: 2,
        sourceNoteId: null,
        title: 'Gym',
        details: null,
        repeatPattern: 'weekly',
        repeatDaysCsv: '1',
        createdAt: DateTime(2026, 3, 1),
        archived: false,
        manualOrder: 0,
      );

      expect(
        formatRoutineScheduleSummary(routine, languageCode: 'de'),
        'Jeden Mo',
      );
      expect(
        formatRoutineScheduleSummary(routine, languageCode: 'ar'),
        'كل الاث',
      );
      expect(
        formatRoutineScheduleSummary(routine, languageCode: 'ru'),
        'Каждый Пн',
      );
    });
  });
}
