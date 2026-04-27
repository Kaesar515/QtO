import 'dart:convert';

import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_strength.dart';
import 'package:mind_flow/ai/domain/entities/suggestion_surface_state.dart';
import 'package:mind_flow/domain/task_priority.dart';

class AiSuggestionDraft {
  final AiSuggestionKind kind;
  final String title;
  final String? details;
  final AiCategory? category;
  final AiCommandIntent commandIntent;
  final String? suggestedDestination;
  final DateTime? dueAt;
  final DateTime? startAt;
  final DateTime? endAt;
  final String? repeatPattern;
  final List<int> repeatDays;
  final TaskPriority? taskPriority;
  final TaskPlacement? taskBucket;
  final int? colorIndex;
  final double? confidence;
  final String? extractedText;
  final String? metadataJson;
  final SuggestionStrength strength;
  final SuggestionSurfaceState surfaceState;

  const AiSuggestionDraft({
    required this.kind,
    required this.title,
    this.details,
    this.category,
    this.commandIntent = AiCommandIntent.none,
    this.suggestedDestination,
    this.dueAt,
    this.startAt,
    this.endAt,
    this.repeatPattern,
    this.repeatDays = const <int>[],
    this.taskPriority,
    this.taskBucket,
    this.colorIndex,
    this.confidence,
    this.extractedText,
    this.metadataJson,
    this.strength = SuggestionStrength.explicit,
    this.surfaceState = SuggestionSurfaceState.inbox,
  });

  bool get hasSchedule => dueAt != null || startAt != null || endAt != null;

  bool get isAllDay =>
      parseAllDay(decodeMetadataJson(metadataJson)['all_day']) ?? false;

  AiSuggestionDraft copyWith({
    AiSuggestionKind? kind,
    String? title,
    String? details,
    AiCategory? category,
    AiCommandIntent? commandIntent,
    String? suggestedDestination,
    DateTime? dueAt,
    DateTime? startAt,
    DateTime? endAt,
    String? repeatPattern,
    List<int>? repeatDays,
    TaskPriority? taskPriority,
    TaskPlacement? taskBucket,
    int? colorIndex,
    double? confidence,
    String? extractedText,
    String? metadataJson,
    SuggestionStrength? strength,
    SuggestionSurfaceState? surfaceState,
  }) {
    return AiSuggestionDraft(
      kind: kind ?? this.kind,
      title: title ?? this.title,
      details: details ?? this.details,
      category: category ?? this.category,
      commandIntent: commandIntent ?? this.commandIntent,
      suggestedDestination: suggestedDestination ?? this.suggestedDestination,
      dueAt: dueAt ?? this.dueAt,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      repeatPattern: repeatPattern ?? this.repeatPattern,
      repeatDays: repeatDays ?? this.repeatDays,
      taskPriority: taskPriority ?? this.taskPriority,
      taskBucket: taskBucket ?? this.taskBucket,
      colorIndex: colorIndex ?? this.colorIndex,
      confidence: confidence ?? this.confidence,
      extractedText: extractedText ?? this.extractedText,
      metadataJson: metadataJson ?? this.metadataJson,
      strength: strength ?? this.strength,
      surfaceState: surfaceState ?? this.surfaceState,
    );
  }

  factory AiSuggestionDraft.fromJson(
    Map<String, dynamic> json, {
    required AiCommandIntent fallbackCommandIntent,
  }) {
    final metadata = decodeMetadataJson(_nullableString(json['metadata_json']));
    final kind = AiSuggestionKind.fromValue(
      json['kind']?.toString() ?? json['type']?.toString(),
    );
    final title = json['title']?.toString().trim() ??
        json['text']?.toString().trim() ??
        '';
    final dateText = _nullableString(json['date_text']);
    final timeText = _nullableString(json['time_text']);
    final locationText = _nullableString(json['location']);
    final repeatText = _nullableString(json['repeat_text']);
    final normalizedDetails = _normalizeCompactDetails(
      explicitDetails: _nullableString(json['details']),
      dateText: dateText,
      timeText: timeText,
      locationText: locationText,
      repeatText: repeatText,
    );
    final normalizedExtractedText = _normalizeExtractedText(
      explicitExtractedText: _nullableString(json['extracted_text']) ??
          _nullableString(json['text']),
      title: title,
      dateText: dateText,
      timeText: timeText,
      locationText: locationText,
      repeatText: repeatText,
    );

    if (kind == null || title.isEmpty) {
      throw const FormatException('Invalid AI suggestion payload.');
    }

    return AiSuggestionDraft(
      kind: kind,
      title: title,
      details: normalizedDetails,
      category: AiCategory.fromValue(
        json['category']?.toString() ?? json['label']?.toString(),
      ),
      commandIntent: AiCommandIntent.fromValue(
        json['command_intent']?.toString(),
      ).isNone
          ? fallbackCommandIntent
          : AiCommandIntent.fromValue(json['command_intent']?.toString()),
      suggestedDestination: _nullableString(json['suggested_destination']) ??
          _nullableString(json['destination']) ??
          normalizeTaskBucketValue(
            json['task_bucket'] ?? metadata['task_bucket'],
          ),
      dueAt: _parseDateTime(json['due_at'] ?? json['date']),
      startAt: _parseDateTime(json['start_at']),
      endAt: _parseDateTime(json['end_at']),
      repeatPattern: _nullableString(json['repeat_pattern']) ??
          repeatText ??
          _nullableString(metadata['repeat_pattern']),
      repeatDays:
          parseRepeatDays(json['repeat_days'] ?? metadata['repeat_days']),
      taskPriority: parseTaskPriority(
        json['task_priority'] ?? json['priority'] ?? metadata['task_priority'],
      ),
      taskBucket: parseTaskBucket(
        json['task_bucket'] ??
            metadata['task_bucket'] ??
            json['suggested_destination'] ??
            json['destination'],
      ),
      colorIndex: parseColorIndex(
        json['color_index'] ?? metadata['color_index'],
      ),
      confidence: _parseDouble(json['confidence']),
      extractedText: normalizedExtractedText,
      metadataJson: buildMetadataJson(
        existingMetadataJson: _nullableString(json['metadata_json']),
        taskPriority: parseTaskPriority(
          json['task_priority'] ??
              json['priority'] ??
              metadata['task_priority'],
        ),
        taskBucket: parseTaskBucket(
          json['task_bucket'] ??
              metadata['task_bucket'] ??
              json['suggested_destination'] ??
              json['destination'],
        ),
        repeatDays:
            parseRepeatDays(json['repeat_days'] ?? metadata['repeat_days']),
        colorIndex: parseColorIndex(
          json['color_index'] ?? metadata['color_index'],
        ),
        allDay: parseAllDay(json['all_day'] ?? metadata['all_day']),
      ),
      strength: SuggestionStrength.fromValue(json['strength']?.toString()),
      surfaceState: SuggestionSurfaceState.fromValue(
        json['surface_state']?.toString(),
      ),
    );
  }

  String? encodeMetadataJson() {
    return buildMetadataJson(
      existingMetadataJson: metadataJson,
      taskPriority: taskPriority,
      taskBucket: taskBucket,
      repeatDays: repeatDays,
      colorIndex: colorIndex,
      allDay: parseAllDay(decodeMetadataJson(metadataJson)['all_day']),
    );
  }

  static Map<String, dynamic> decodeMetadataJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const <String, dynamic>{};
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      return const <String, dynamic>{};
    }
    return const <String, dynamic>{};
  }

  static String? buildMetadataJson({
    String? existingMetadataJson,
    TaskPriority? taskPriority,
    TaskPlacement? taskBucket,
    List<int>? repeatDays,
    int? colorIndex,
    bool? allDay,
  }) {
    final metadata = <String, dynamic>{
      ...decodeMetadataJson(existingMetadataJson),
    };

    if (taskPriority != null) {
      metadata['task_priority'] = taskPriority.value;
    } else {
      metadata.remove('task_priority');
    }

    if (taskBucket != null) {
      metadata['task_bucket'] = taskBucket.value;
    } else {
      metadata.remove('task_bucket');
    }

    final normalizedRepeatDays = <int>[
      ...parseRepeatDays(repeatDays),
    ]..sort();
    if (normalizedRepeatDays.isNotEmpty) {
      metadata['repeat_days'] = normalizedRepeatDays;
    } else {
      metadata.remove('repeat_days');
    }

    if (colorIndex != null) {
      metadata['color_index'] = colorIndex;
    } else {
      metadata.remove('color_index');
    }

    if (allDay == true) {
      metadata['all_day'] = true;
    } else {
      metadata.remove('all_day');
    }

    if (metadata.isEmpty) {
      return null;
    }
    return jsonEncode(metadata);
  }

  static bool? parseAllDay(dynamic raw) {
    if (raw == null) return null;
    if (raw is bool) {
      return raw;
    }
    final normalized = raw.toString().trim().toLowerCase();
    if (normalized == 'true') {
      return true;
    }
    if (normalized == 'false') {
      return false;
    }
    return null;
  }

  static TaskPriority? parseTaskPriority(dynamic raw) {
    if (raw == null) return null;
    final normalized = raw.toString().trim().toLowerCase();
    switch (normalized.replaceAll(' ', '_')) {
      case 'must_do':
      case 'mustdo':
      case 'urgent':
      case 'critical':
        return TaskPriority.mustDo;
      case 'important':
      case 'high':
      case 'high_priority':
        return TaskPriority.important;
      case 'want_to_do':
      case 'want':
      case 'wanttodo':
      case 'nice_to_have':
      case 'optional':
        return TaskPriority.wantToDo;
      case 'low_priority':
      case 'low':
      case 'later':
      case 'someday':
        return TaskPriority.lowPriority;
    }
    return null;
  }

  static TaskPlacement? parseTaskBucket(dynamic raw) {
    final normalized = normalizeTaskBucketValue(raw);
    if (normalized == null) return null;
    return TaskPlacement.fromValue(normalized);
  }

  static String? normalizeTaskBucketValue(dynamic raw) {
    if (raw == null) return null;
    final normalized = raw.toString().trim().toLowerCase().replaceAll(' ', '_');
    switch (normalized) {
      case 'today':
      case 'now':
      case 'asap':
      case 'tonight':
        return TaskPlacement.today.value;
      case 'week':
      case 'this_week':
      case 'tomorrow':
      case 'next_week':
        return TaskPlacement.week.value;
      case 'scheduled':
      case 'specific_day':
      case 'date':
      case 'calendar':
        return TaskPlacement.scheduled.value;
      case 'backlog':
      case 'later':
        return TaskPlacement.backlog.value;
      default:
        return null;
    }
  }

  static List<int> parseRepeatDays(dynamic raw) {
    if (raw == null) return const <int>[];
    final weekdays = <int>{};

    void addWeekday(dynamic value) {
      if (value == null) return;
      if (value is num) {
        final normalized = value.toInt();
        if (normalized >= 1 && normalized <= 7) {
          weekdays.add(normalized);
        }
        return;
      }

      final normalized = value.toString().trim().toLowerCase();
      if (normalized.isEmpty) return;
      if (normalized == '\u043f\u044f\u0442\u043d\u0438\u0446\u0443') {
        weekdays.add(DateTime.friday);
        return;
      }
      final asInt = int.tryParse(normalized);
      if (asInt != null && asInt >= 1 && asInt <= 7) {
        weekdays.add(asInt);
        return;
      }

      const weekdayMap = <String, int>{
        'mon': DateTime.monday,
        'monday': DateTime.monday,
        'montag': DateTime.monday,
        'понедельник': DateTime.monday,
        'الاثنين': DateTime.monday,
        'tue': DateTime.tuesday,
        'tues': DateTime.tuesday,
        'tuesday': DateTime.tuesday,
        'dienstag': DateTime.tuesday,
        'вторник': DateTime.tuesday,
        'الثلاثاء': DateTime.tuesday,
        'wed': DateTime.wednesday,
        'wednesday': DateTime.wednesday,
        'mittwoch': DateTime.wednesday,
        'среда': DateTime.wednesday,
        'среду': DateTime.wednesday,
        'الأربعاء': DateTime.wednesday,
        'thu': DateTime.thursday,
        'thur': DateTime.thursday,
        'thursday': DateTime.thursday,
        'donnerstag': DateTime.thursday,
        'четверг': DateTime.thursday,
        'الخميس': DateTime.thursday,
        'fri': DateTime.friday,
        'friday': DateTime.friday,
        'freitag': DateTime.friday,
        'пятница': DateTime.friday,
        'الجمعة': DateTime.friday,
        'sat': DateTime.saturday,
        'saturday': DateTime.saturday,
        'samstag': DateTime.saturday,
        'суббота': DateTime.saturday,
        'السبت': DateTime.saturday,
        'sun': DateTime.sunday,
        'sunday': DateTime.sunday,
        'sonntag': DateTime.sunday,
        'воскресенье': DateTime.sunday,
        'الأحد': DateTime.sunday,
      };
      final weekday = weekdayMap[normalized];
      if (weekday != null) {
        weekdays.add(weekday);
      }
    }

    if (raw is Iterable) {
      for (final value in raw) {
        addWeekday(value);
      }
    } else {
      for (final value in raw.toString().split(RegExp(r'[\s,/|]+'))) {
        addWeekday(value);
      }
    }

    final ordered = weekdays.toList()..sort();
    return ordered;
  }

  static int? parseColorIndex(dynamic raw) {
    if (raw == null) return null;
    final value = raw is num ? raw.toInt() : int.tryParse(raw.toString());
    if (value == null || value <= 0) return null;
    return value;
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw == null) return null;
    final value = raw.toString().trim();
    if (value.isEmpty || value.toLowerCase() == 'null') return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  static double? _parseDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString());
  }

  static String? _normalizeCompactDetails({
    required String? explicitDetails,
    required String? dateText,
    required String? timeText,
    required String? locationText,
    required String? repeatText,
  }) {
    if (explicitDetails != null && explicitDetails.trim().isNotEmpty) {
      return explicitDetails.trim();
    }
    final parts = <String>[
      if (dateText != null) dateText,
      if (timeText != null) timeText,
      if (locationText != null) locationText,
      if (repeatText != null) repeatText,
    ];
    if (parts.isEmpty) {
      return null;
    }
    return parts.join(' | ');
  }

  static String? _normalizeExtractedText({
    required String? explicitExtractedText,
    required String title,
    required String? dateText,
    required String? timeText,
    required String? locationText,
    required String? repeatText,
  }) {
    if (explicitExtractedText != null && explicitExtractedText.trim().isNotEmpty) {
      return explicitExtractedText.trim();
    }
    final parts = <String>[
      title,
      if (dateText != null) dateText,
      if (timeText != null) timeText,
      if (locationText != null) locationText,
      if (repeatText != null) repeatText,
    ];
    final normalized = parts.where((item) => item.trim().isNotEmpty).join(' ');
    return normalized.trim().isEmpty ? null : normalized.trim();
  }

  static String? _nullableString(dynamic raw) {
    if (raw == null) return null;
    final value = raw.toString().trim();
    return value.isEmpty ? null : value;
  }
}
