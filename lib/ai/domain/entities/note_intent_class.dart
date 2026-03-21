enum NoteIntentClass {
  explicitCommand('explicit_command'),
  actionableMixed('actionable_mixed'),
  ideaNote('idea_note'),
  passiveNote('passive_note');

  const NoteIntentClass(this.value);

  final String value;

  static NoteIntentClass? fromValue(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase();
    for (final value in NoteIntentClass.values) {
      if (value.value == normalized) return value;
    }
    return null;
  }
}
