enum TaskPlacement {
  today('today'),
  week('week'),
  scheduled('scheduled'),
  backlog('backlog');

  const TaskPlacement(this.value);

  final String value;

  static TaskPlacement fromValue(String? raw, {DateTime? dueAt}) {
    if (raw != null) {
      final normalized = raw.trim().toLowerCase();
      for (final value in TaskPlacement.values) {
        if (value.value == normalized) return value;
      }
    }
    return dueAt != null ? TaskPlacement.scheduled : TaskPlacement.backlog;
  }
}
