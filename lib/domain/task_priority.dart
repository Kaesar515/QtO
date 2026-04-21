enum TaskPriority {
  mustDo('must_do', 'Must Do'),
  important('important', 'Important'),
  wantToDo('want_to_do', 'Want To Do'),
  lowPriority('low_priority', 'Low Priority');

  const TaskPriority(this.value, this.label);

  final String value;
  final String label;

  static TaskPriority fromValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final priority in TaskPriority.values) {
      if (priority.value == normalized) {
        return priority;
      }
    }
    return TaskPriority.important;
  }
}
