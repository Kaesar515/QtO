enum AiSuggestionKind {
  task('task'),
  event('event'),
  routine('routine'),
  label('label');

  const AiSuggestionKind(this.value);

  final String value;

  static AiSuggestionKind? fromValue(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase();
    for (final value in AiSuggestionKind.values) {
      if (value.value == normalized) return value;
    }
    return null;
  }
}
