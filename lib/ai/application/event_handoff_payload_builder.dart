class ResolvedEventCalendarPayload {
  final String title;
  final String? description;
  final DateTime? startAt;
  final DateTime? endAt;

  const ResolvedEventCalendarPayload({
    required this.title,
    required this.description,
    required this.startAt,
    required this.endAt,
  });
}

class EventHandoffPayloadBuilder {
  static final RegExp _twelveHourTimePattern = RegExp(
    r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b',
    caseSensitive: false,
  );
  static final RegExp _explicitTimePattern = RegExp(
    r'\b(?:at|um|в|الساعة)\s*(\d{1,2})(?::(\d{2}))?\b',
    caseSensitive: false,
  );
  static final RegExp _twentyFourHourPattern = RegExp(r'\b(\d{1,2}):(\d{2})\b');
  static final RegExp _numericDatePattern = RegExp(
    r'\b(\d{1,2})[/-](\d{1,2})(?:[/-](\d{2,4}))?\b',
  );
  static const Map<String, int> _weekdayMap = <String, int>{
    'monday': DateTime.monday,
    'montag': DateTime.monday,
    'понедельник': DateTime.monday,
    'الاثنين': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'dienstag': DateTime.tuesday,
    'вторник': DateTime.tuesday,
    'الثلاثاء': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'mittwoch': DateTime.wednesday,
    'среда': DateTime.wednesday,
    'среду': DateTime.wednesday,
    'الأربعاء': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'donnerstag': DateTime.thursday,
    'четверг': DateTime.thursday,
    'الخميس': DateTime.thursday,
    'friday': DateTime.friday,
    'freitag': DateTime.friday,
    'пятница': DateTime.friday,
    'الجمعة': DateTime.friday,
    'saturday': DateTime.saturday,
    'samstag': DateTime.saturday,
    'суббота': DateTime.saturday,
    'السبت': DateTime.saturday,
    'sunday': DateTime.sunday,
    'sonntag': DateTime.sunday,
    'воскресенье': DateTime.sunday,
    'الأحد': DateTime.sunday,
  };

  const EventHandoffPayloadBuilder._();

  static ResolvedEventCalendarPayload build({
    required String title,
    String? suggestionDetails,
    String? extractedText,
    DateTime? startAt,
    DateTime? dueAt,
    DateTime? endAt,
    String? sourceNoteRefinedText,
    String? sourceNoteOriginalText,
    DateTime? now,
  }) {
    final noteBody = _pickNoteBody(
      sourceNoteRefinedText: sourceNoteRefinedText,
      sourceNoteOriginalText: sourceNoteOriginalText,
    );
    final inferenceSource = <String>[
      extractedText?.trim() ?? '',
      suggestionDetails?.trim() ?? '',
      title.trim(),
      noteBody ?? '',
    ].where((item) => item.isNotEmpty).join('\n');

    final inferredSchedule = _inferSchedule(
      source: inferenceSource,
      baseStartAt: startAt ?? dueAt,
      now: now ?? DateTime.now(),
    );
    final resolvedStartAt = _resolveStartAt(
      explicitStartAt: startAt ?? dueAt,
      inferredSchedule: inferredSchedule,
    );
    final resolvedEndAt =
        endAt ?? _defaultEndAt(resolvedStartAt, inferredSchedule?.hasExplicitTime == true);

    return ResolvedEventCalendarPayload(
      title: title,
      description: _buildDescription(
        title: title,
        suggestionDetails: suggestionDetails,
        extractedText: extractedText,
        noteBody: noteBody,
      ),
      startAt: resolvedStartAt,
      endAt: resolvedEndAt,
    );
  }

  static String? _pickNoteBody({
    String? sourceNoteRefinedText,
    String? sourceNoteOriginalText,
  }) {
    final refined = sourceNoteRefinedText?.trim();
    if (refined != null && refined.isNotEmpty) {
      return refined;
    }
    final original = sourceNoteOriginalText?.trim();
    if (original != null && original.isNotEmpty) {
      return original;
    }
    return null;
  }

  static String? _buildDescription({
    required String title,
    String? suggestionDetails,
    String? extractedText,
    String? noteBody,
  }) {
    final parts = <String>[];
    void addIfDistinct(String? value) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        return;
      }
      if (_normalize(trimmed) == _normalize(title)) {
        return;
      }
      if (parts.any((item) => _normalize(item) == _normalize(trimmed))) {
        return;
      }
      parts.add(trimmed);
    }

    addIfDistinct(suggestionDetails);
    addIfDistinct(noteBody);
    addIfDistinct(extractedText);

    if (parts.isEmpty) {
      return null;
    }

    final description = parts.join('\n\n');
    if (description.length <= 1500) {
      return description;
    }
    return '${description.substring(0, 1497).trimRight()}...';
  }

  static String _normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  static DateTime? _resolveStartAt({
    required DateTime? explicitStartAt,
    required _InferredEventSchedule? inferredSchedule,
  }) {
    if (explicitStartAt == null) {
      return inferredSchedule?.startAt;
    }
    if (inferredSchedule == null) {
      return explicitStartAt;
    }
    final explicitHasMeaningfulTime =
        explicitStartAt.hour != 0 || explicitStartAt.minute != 0;
    if (explicitHasMeaningfulTime || !inferredSchedule.hasExplicitTime) {
      return explicitStartAt;
    }
    return DateTime(
      explicitStartAt.year,
      explicitStartAt.month,
      explicitStartAt.day,
      inferredSchedule.startAt.hour,
      inferredSchedule.startAt.minute,
    );
  }

  static DateTime? _defaultEndAt(DateTime? startAt, bool hasExplicitTime) {
    if (startAt == null || !hasExplicitTime) {
      return null;
    }
    return startAt.add(const Duration(hours: 1));
  }

  static _InferredEventSchedule? _inferSchedule({
    required String source,
    required DateTime? baseStartAt,
    required DateTime now,
  }) {
    if (source.trim().isEmpty) {
      return null;
    }

    final normalizedNow = DateTime(now.year, now.month, now.day);
    DateTime? date = baseStartAt == null
        ? null
        : DateTime(baseStartAt.year, baseStartAt.month, baseStartAt.day);
    final lower = source.toLowerCase();

    final numericDateMatch = _numericDatePattern.firstMatch(lower);
    if (numericDateMatch != null) {
      final first = int.tryParse(numericDateMatch.group(1)!);
      final second = int.tryParse(numericDateMatch.group(2)!);
      final yearRaw = numericDateMatch.group(3);
      if (first != null && second != null) {
        final parsedYear = yearRaw == null
            ? now.year
            : int.tryParse(yearRaw.length == 2 ? '20$yearRaw' : yearRaw);
        if (parsedYear != null) {
          date = DateTime(parsedYear, second, first);
        }
      }
    }

    date ??= _inferRelativeDate(lower, normalizedNow);
    date ??= _inferWeekdayDate(lower, normalizedNow);

    final parsedTime = _parseTime(lower);
    if (date == null && parsedTime == null) {
      return null;
    }

    if (date == null && parsedTime != null) {
      final candidate = DateTime(
        normalizedNow.year,
        normalizedNow.month,
        normalizedNow.day,
        parsedTime.hour,
        parsedTime.minute,
      );
      date = candidate.isBefore(now.subtract(const Duration(minutes: 1)))
          ? normalizedNow.add(const Duration(days: 1))
          : normalizedNow;
    }

    if (date == null) {
      return null;
    }

    if (parsedTime == null) {
      return _InferredEventSchedule(startAt: date, hasExplicitTime: false);
    }

    return _InferredEventSchedule(
      startAt: DateTime(
        date.year,
        date.month,
        date.day,
        parsedTime.hour,
        parsedTime.minute,
      ),
      hasExplicitTime: true,
    );
  }

  static DateTime? _inferRelativeDate(String lower, DateTime today) {
    if (lower.contains('tomorrow') ||
        lower.contains('morgen') ||
        lower.contains('غدا') ||
        lower.contains('غدًا') ||
        lower.contains('завтра')) {
      return today.add(const Duration(days: 1));
    }
    if (lower.contains('today') ||
        lower.contains('tonight') ||
        lower.contains('heute') ||
        lower.contains('اليوم') ||
        lower.contains('الليلة') ||
        lower.contains('сегодня')) {
      return today;
    }
    return null;
  }

  static DateTime? _inferWeekdayDate(String lower, DateTime today) {
    for (final entry in _weekdayMap.entries) {
      if (!lower.contains(entry.key)) {
        continue;
      }
      final delta = (entry.value - today.weekday + 7) % 7;
      return today.add(Duration(days: delta == 0 ? 7 : delta));
    }
    return null;
  }

  static _ParsedTimeOfDay? _parseTime(String lower) {
    final twelveHour = _twelveHourTimePattern.firstMatch(lower);
    if (twelveHour != null) {
      final hourRaw = int.tryParse(twelveHour.group(1)!);
      final minuteRaw = int.tryParse(twelveHour.group(2) ?? '0');
      final meridiem = twelveHour.group(3)?.toLowerCase();
      if (hourRaw != null && minuteRaw != null && meridiem != null) {
        var hour = hourRaw % 12;
        if (meridiem == 'pm') {
          hour += 12;
        }
        return _ParsedTimeOfDay(hour: hour, minute: minuteRaw);
      }
    }

    final explicit = _explicitTimePattern.firstMatch(lower);
    if (explicit != null) {
      final hour = int.tryParse(explicit.group(1)!);
      final minute = int.tryParse(explicit.group(2) ?? '0');
      if (hour != null && minute != null) {
        return _ParsedTimeOfDay(hour: hour, minute: minute);
      }
    }

    final twentyFour = _twentyFourHourPattern.firstMatch(lower);
    if (twentyFour != null) {
      final hour = int.tryParse(twentyFour.group(1)!);
      final minute = int.tryParse(twentyFour.group(2)!);
      if (hour != null && minute != null) {
        return _ParsedTimeOfDay(hour: hour, minute: minute);
      }
    }

    return null;
  }
}

class _InferredEventSchedule {
  final DateTime startAt;
  final bool hasExplicitTime;

  const _InferredEventSchedule({
    required this.startAt,
    required this.hasExplicitTime,
  });
}

class _ParsedTimeOfDay {
  final int hour;
  final int minute;

  const _ParsedTimeOfDay({
    required this.hour,
    required this.minute,
  });
}
