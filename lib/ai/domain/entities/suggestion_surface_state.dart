enum SuggestionSurfaceState {
  inbox('inbox'),
  noteOnly('note_only');

  const SuggestionSurfaceState(this.value);

  final String value;

  static SuggestionSurfaceState fromValue(String? raw) {
    if (raw == null) return SuggestionSurfaceState.inbox;
    final normalized = raw.trim().toLowerCase();
    for (final value in SuggestionSurfaceState.values) {
      if (value.value == normalized) return value;
    }
    return SuggestionSurfaceState.inbox;
  }
}
