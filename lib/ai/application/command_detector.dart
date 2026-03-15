import 'package:mind_flow/ai/domain/entities/suggestion_type.dart';

class CommandDetector {
  static const List<String> taskCommands = ['make task', 'add task', 'todo'];
  static const List<String> eventCommands = ['make event', 'add event', 'calendar'];
  static const List<String> routineCommands = ['make routine', 'add routine', 'habit'];

  /// Detects if a note contains a specific command trailing at the end.
  /// Returns a map with the cleaned content and the detected suggestion type.
  Map<String, dynamic> detect(String input) {
    String lowerInput = input.toLowerCase().trim();
    
    for (var command in taskCommands) {
      if (lowerInput.endsWith('ai $command')) {
        return {
          'content': input.substring(0, input.length - (command.length + 3)).trim(),
          'type': SuggestionType.task,
        };
      }
    }

    for (var command in eventCommands) {
      if (lowerInput.endsWith('ai $command')) {
        return {
          'content': input.substring(0, input.length - (command.length + 3)).trim(),
          'type': SuggestionType.event,
        };
      }
    }

    for (var command in routineCommands) {
      if (lowerInput.endsWith('ai $command')) {
        return {
          'content': input.substring(0, input.length - (command.length + 3)).trim(),
          'type': SuggestionType.routine,
        };
      }
    }

    return {
      'content': input,
      'type': null,
    };
  }
}
