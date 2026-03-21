enum SuggestionStrength {
  explicit('explicit'),
  soft('soft');

  const SuggestionStrength(this.value);

  final String value;

  static SuggestionStrength fromValue(String? raw) {
    if (raw == null) return SuggestionStrength.explicit;
    final normalized = raw.trim().toLowerCase();
    for (final value in SuggestionStrength.values) {
      if (value.value == normalized) return value;
    }
    return SuggestionStrength.explicit;
  }
}
