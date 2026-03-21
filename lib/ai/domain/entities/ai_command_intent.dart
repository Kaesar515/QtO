enum AiCommandIntent {
  none('none'),
  makeTask('make_task'),
  makeEvent('make_event'),
  makeRoutine('make_routine'),
  addIdea('add_idea'),
  labelIdea('label_idea'),
  addToCalendar('add_to_calendar');

  const AiCommandIntent(this.value);

  final String value;

  bool get isNone => this == AiCommandIntent.none;

  static AiCommandIntent fromValue(String? raw) {
    if (raw == null) return AiCommandIntent.none;
    final normalized = raw.trim().toLowerCase();
    for (final value in AiCommandIntent.values) {
      if (value.value == normalized) return value;
    }
    return AiCommandIntent.none;
  }
}
