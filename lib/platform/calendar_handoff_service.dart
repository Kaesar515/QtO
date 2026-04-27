import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final calendarHandoffServiceProvider = Provider<CalendarHandoffService>((ref) {
  return const CalendarHandoffService();
});

class CalendarHandoffResult {
  final bool completed;
  final String? externalRef;
  final String? reason;

  const CalendarHandoffResult({
    required this.completed,
    this.externalRef,
    this.reason,
  });
}

class CalendarHandoffService {
  static const MethodChannel _channel =
      MethodChannel('mindflow/calendar_handoff');

  const CalendarHandoffService();

  Future<CalendarHandoffResult> openCreateEvent({
    required String title,
    String? description,
    DateTime? startAt,
    DateTime? endAt,
    bool isAllDay = false,
  }) async {
    if (!(Platform.isAndroid || Platform.isIOS)) {
      return const CalendarHandoffResult(
        completed: false,
        reason: 'unsupported_platform',
      );
    }

    final payload = <String, dynamic>{
      'title': title,
      'description': description,
      'startAtMillis': startAt?.millisecondsSinceEpoch,
      'endAtMillis': endAt?.millisecondsSinceEpoch,
      'isAllDay': isAllDay,
    };

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
          'openCreateEvent', payload);
      return CalendarHandoffResult(
        completed: result?['completed'] == true,
        externalRef: result?['externalRef']?.toString(),
        reason: result?['reason']?.toString(),
      );
    } on PlatformException catch (error) {
      return CalendarHandoffResult(
        completed: false,
        reason: error.code,
      );
    }
  }
}
