enum AiCategory {
  task('task'),
  event('event'),
  idea('idea'),
  study('study'),
  personal('personal'),
  work('work'),
  shopping('shopping'),
  routine('routine');

  const AiCategory(this.value);

  final String value;

  static AiCategory? fromValue(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase();
    for (final value in AiCategory.values) {
      if (value.value == normalized) return value;
    }
    return null;
  }
}
