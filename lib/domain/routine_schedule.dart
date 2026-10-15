import 'package:mind_flow/domain/calendar_date.dart';
import 'package:mind_flow/database/app_database.dart';

const List<int> _weekdayOrder = <int>[1, 2, 3, 4, 5, 6, 7];
const List<String> _weekdayShortLabels = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _weekdayShortLabelsAr = <String>[
  'الاث',
  'الثل',
  'الأر',
  'الخم',
  'الجم',
  'السب',
  'الأح',
];

const List<String> _weekdayShortLabelsDe = <String>[
  'Mo',
  'Di',
  'Mi',
  'Do',
  'Fr',
  'Sa',
  'So',
];

const List<String> _weekdayShortLabelsRu = <String>[
  'Пн',
  'Вт',
  'Ср',
  'Чт',
  'Пт',
  'Сб',
  'Вс',
];

String normalizeRoutineRepeatPattern(String pattern) {
  switch (pattern.trim().toLowerCase()) {
    case 'daily':
      return 'daily';
    case 'weekly':
      return 'weekly';
    case 'weekdays':
      return 'weekdays';
    case 'selected_days':
      return 'selected_days';
    default:
      return 'daily';
  }
}

Set<int> decodeRoutineRepeatDays(String? csv) {
  if (csv == null || csv.trim().isEmpty) {
    return <int>{};
  }

  final parsed = csv
      .split(',')
      .map((part) => int.tryParse(part.trim()))
      .whereType<int>()
      .where((weekday) => weekday >= 1 && weekday <= 7)
      .toSet();
  return parsed;
}

String? encodeRoutineRepeatDaysCsv(Iterable<int> weekdays) {
  final ordered = weekdays
      .where((weekday) => weekday >= 1 && weekday <= 7)
      .toSet()
      .toList()
    ..sort();
  if (ordered.isEmpty) {
    return null;
  }
  return ordered.join(',');
}

String weekdayShortLabel(int weekday, {String languageCode = 'en'}) {
  if (weekday < 1 || weekday > 7) {
    return '';
  }
  final labels = switch (languageCode) {
    'ar' => _weekdayShortLabelsAr,
    'de' => _weekdayShortLabelsDe,
    'ru' => _weekdayShortLabelsRu,
    _ => _weekdayShortLabels,
  };
  return labels[weekday - 1];
}

DateTime normalizeRoutineDate(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

String routineDayKey(DateTime date) {
  final normalized = normalizeRoutineDate(date);
  return '${normalized.year.toString().padLeft(4, '0')}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
}

Set<int> routineScheduledWeekdays(RoutineItem routine) {
  final pattern = normalizeRoutineRepeatPattern(routine.repeatPattern);
  final storedDays = decodeRoutineRepeatDays(routine.repeatDaysCsv);

  switch (pattern) {
    case 'daily':
      return _weekdayOrder.toSet();
    case 'weekly':
      if (storedDays.isNotEmpty) {
        return <int>{storedDays.first};
      }
      return <int>{normalizeRoutineDate(routine.createdAt).weekday};
    case 'weekdays':
      return <int>{1, 2, 3, 4, 5};
    case 'selected_days':
      return storedDays;
  }
  return _weekdayOrder.toSet();
}

bool isRoutineScheduledOnDate(RoutineItem routine, DateTime date) {
  final normalizedDate = normalizeRoutineDate(date);
  final createdDate = normalizeRoutineDate(routine.createdAt);
  if (normalizedDate.isBefore(createdDate)) {
    return false;
  }

  final pattern = normalizeRoutineRepeatPattern(routine.repeatPattern);
  switch (pattern) {
    case 'daily':
      return true;
    case 'weekly':
    case 'weekdays':
    case 'selected_days':
      final weekdays = routineScheduledWeekdays(routine);
      return weekdays.contains(normalizedDate.weekday);
  }
  return true;
}

String formatRoutineScheduleSummary(
  RoutineItem routine, {
  String languageCode = 'en',
}) {
  final pattern = normalizeRoutineRepeatPattern(routine.repeatPattern);
  switch (pattern) {
    case 'daily':
      return switch (languageCode) {
        'ar' => 'يوميًا',
        'de' => 'Täglich',
        'ru' => 'Ежедневно',
        _ => 'Daily',
      };
    case 'weekly':
      final weekdays = routineScheduledWeekdays(routine).toList()..sort();
      final weeklyDay = weekdays.isEmpty ? null : weekdays.first;
      if (weeklyDay == null) {
        return switch (languageCode) {
          'ar' => 'أسبوعيًا',
          'de' => 'Wöchentlich',
          'ru' => 'Еженедельно',
          _ => 'Weekly',
        };
      }
      final dayLabel = weekdayShortLabel(
        weeklyDay,
        languageCode: languageCode,
      );
      return switch (languageCode) {
        'ar' => 'كل $dayLabel',
        'de' => 'Jeden $dayLabel',
        'ru' => 'Каждый $dayLabel',
        _ => 'Every $dayLabel',
      };
    case 'weekdays':
      return switch (languageCode) {
        'ar' => 'أيام الأسبوع',
        'de' => 'Werktage',
        'ru' => 'Будни',
        _ => 'Weekdays',
      };
    case 'selected_days':
      final labels = routineScheduledWeekdays(routine).toList()..sort();
      if (labels.isEmpty) {
        return switch (languageCode) {
          'ar' => 'أيام محددة',
          'de' => 'Ausgewählte Tage',
          'ru' => 'Выбранные дни',
          _ => 'Selected days',
        };
      }
      return labels
          .map((weekday) => weekdayShortLabel(
                weekday,
                languageCode: languageCode,
              ))
          .join(', ');
  }
  return switch (languageCode) {
    'ar' => 'يوميًا',
    'de' => 'Täglich',
    'ru' => 'Ежедневно',
    _ => 'Daily',
  };
}

int countRoutineScheduledDays(
  RoutineItem routine,
  DateTime startDate,
  DateTime endDate,
) {
  final start = normalizeRoutineDate(startDate);
  final end = normalizeRoutineDate(endDate);
  if (end.isBefore(start)) {
    return 0;
  }

  var total = 0;
  for (var cursor = start;
      !cursor.isAfter(end);
      cursor = cursor.shiftCalendarDays(1)) {
    if (isRoutineScheduledOnDate(routine, cursor)) {
      total++;
    }
  }
  return total;
}

int countRoutineCompletedScheduledDays(
  RoutineItem routine,
  Set<String> completedDayKeys,
  DateTime startDate,
  DateTime endDate,
) {
  final start = normalizeRoutineDate(startDate);
  final end = normalizeRoutineDate(endDate);
  if (end.isBefore(start)) {
    return 0;
  }

  var total = 0;
  for (var cursor = start;
      !cursor.isAfter(end);
      cursor = cursor.shiftCalendarDays(1)) {
    if (isRoutineScheduledOnDate(routine, cursor) &&
        completedDayKeys.contains(routineDayKey(cursor))) {
      total++;
    }
  }
  return total;
}

int calculateRoutineStreak(
  RoutineItem routine,
  Set<String> completedDayKeys, {
  DateTime? anchorDate,
}) {
  final anchor = normalizeRoutineDate(anchorDate ?? DateTime.now());
  final created = normalizeRoutineDate(routine.createdAt);
  if (anchor.isBefore(created)) {
    return 0;
  }

  var cursor = anchor;
  while (
      !cursor.isBefore(created) && !isRoutineScheduledOnDate(routine, cursor)) {
    cursor = cursor.shiftCalendarDays(-(1));
  }

  if (cursor.isBefore(created) ||
      !completedDayKeys.contains(routineDayKey(cursor))) {
    return 0;
  }

  var streak = 0;
  while (!cursor.isBefore(created)) {
    if (isRoutineScheduledOnDate(routine, cursor)) {
      if (!completedDayKeys.contains(routineDayKey(cursor))) {
        break;
      }
      streak++;
    }
    cursor = cursor.shiftCalendarDays(-(1));
  }
  return streak;
}

DateTime? lastRoutineCompletionDate(Set<String> completedDayKeys) {
  if (completedDayKeys.isEmpty) {
    return null;
  }
  final ordered = completedDayKeys.toList()..sort();
  final last = ordered.last;
  final parts = last.split('-');
  if (parts.length != 3) {
    return null;
  }
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) {
    return null;
  }
  return DateTime(year, month, day);
}
