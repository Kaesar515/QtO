import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';

class CommandDetector {
  static const _prefixes = ['ai', 'qto', 'mindflow'];
  static const Map<AiCommandIntent, List<String>> _commands = {
    AiCommandIntent.makeTask: ['make task', 'add task', 'todo'],
    AiCommandIntent.makeEvent: ['make event', 'add event'],
    AiCommandIntent.addToCalendar: ['add to calendar', 'calendar'],
    AiCommandIntent.makeRoutine: ['make routine', 'add routine', 'habit'],
    AiCommandIntent.addIdea: ['add idea'],
    AiCommandIntent.labelIdea: ['label idea'],
  };

  /// Detects if a note contains a specific command trailing at the end.
  /// Returns normalized content and the detected command intent.
  Map<String, dynamic> detect(String input) {
    final trimmed = input.trim();
    final lowerInput = trimmed.toLowerCase();

    for (final prefix in _prefixes) {
      for (final entry in _commands.entries) {
        for (final command in entry.value) {
          final prefixPattern = RegExp(
            '^$prefix\\s+${RegExp.escape(command)}\\b[:\\s-]*(.*)\$',
            caseSensitive: false,
            dotAll: true,
          );
          final prefixMatch = prefixPattern.firstMatch(trimmed);
          if (prefixMatch != null) {
            return {
              'content': (prefixMatch.group(1) ?? '').trim(),
              'intent': entry.key,
            };
          }

          final suffix = '$prefix $command';
          if (lowerInput.endsWith(suffix)) {
            return {
              'content':
                  trimmed.substring(0, trimmed.length - suffix.length).trim(),
              'intent': entry.key,
            };
          }
        }
      }
    }

    return {
      'content': input.trim(),
      'intent': AiCommandIntent.none,
    };
  }

  AiCommandIntent detectIntent(String input) {
    final result = detect(input);
    final intent = result['intent'];
    if (intent is AiCommandIntent) {
      return intent;
    }
    return AiCommandIntent.none;
  }

  String stripTrailingCommand(String input) {
    final result = detect(input);
    final content = result['content'];
    if (content is String && content.trim().isNotEmpty) {
      return content.trim();
    }
    return input.trim();
  }
}
