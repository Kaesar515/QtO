import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final calendarHandoffServiceProvider = Provider<CalendarHandoffService>((ref) {
  return const CalendarHandoffService();
});

class CalendarHandoffResult {
  final bool editorOpened;
  final bool saveVerified;
  final String? externalRef;
  final String? reason;

  const CalendarHandoffResult({
    bool? editorOpened,
    bool? completed,
    this.saveVerified = false,
    this.externalRef,
    this.reason,
  }) : editorOpened = editorOpened ?? completed ?? false;

  @Deprecated('Use editorOpened; Android cannot verify an external save.')
  bool get completed => editorOpened;
}

class CalendarHandoffService {
  static const MethodChannel _defaultChannel =
      MethodChannel('mindflow/calendar_handoff');

  const CalendarHandoffService({
    MethodChannel channel = _defaultChannel,
    bool? supportsPlatformOverride,
  })  : _channel = channel,
        _supportsPlatformOverride = supportsPlatformOverride;

  final MethodChannel _channel;
  final bool? _supportsPlatformOverride;

  Future<CalendarHandoffResult> openCreateEvent({
    required String title,
    String? description,
    DateTime? startAt,
    DateTime? endAt,
    bool isAllDay = false,
  }) async {
    if (!(_supportsPlatformOverride ??
        (Platform.isAndroid || Platform.isIOS))) {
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
        editorOpened:
            result?['editorOpened'] == true || result?['completed'] == true,
        saveVerified: result?['saveVerified'] == true,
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
