import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/domain/entities/ai_category.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';

void main() {
  group('AiProcessResult', () {
    test('parses structured response with suggestions', () {
      const raw = '''
      {
        "refined_title": "Friday plan",
        "refined_text": "- Call landlord\\n- Meet Sam at 17:00",
        "primary_kind": "task",
        "primary_category": "personal",
        "confidence": 0.82,
        "command_intent": "make_task",
        "suggestions": [
          {
            "kind": "task",
            "title": "Call landlord",
            "category": "personal",
            "suggested_destination": "week",
            "confidence": 0.91,
            "extracted_text": "call landlord tomorrow"
          }
        ],
        "warnings": ["time unresolved"]
      }
      ''';

      final result = AiProcessResult.fromRawResponse(raw);

      expect(result.isSuccess, isTrue);
      expect(result.refinedTitle, 'Friday plan');
      expect(result.primaryKind, AiSuggestionKind.task);
      expect(result.primaryCategory, AiCategory.personal);
      expect(result.commandIntent, AiCommandIntent.makeTask);
      expect(result.suggestions, hasLength(1));
      expect(result.suggestions.first.title, 'Call landlord');
      expect(result.warnings, contains('time unresolved'));
    });

    test('uses fallback command intent when response omits it', () {
      const raw = '''
      {
        "refined_text": "Robot arm idea",
        "suggestions": [
          {
            "kind": "label",
            "title": "Idea",
            "category": "idea"
          }
        ]
      }
      ''';

      final result = AiProcessResult.fromRawResponse(
        raw,
        fallbackCommandIntent: AiCommandIntent.labelIdea,
      );

      expect(result.isSuccess, isTrue);
      expect(result.commandIntent, AiCommandIntent.labelIdea);
      expect(result.suggestions.first.commandIntent, AiCommandIntent.labelIdea);
    });

    test('fails on missing refined text', () {
      const raw = '{"refined_title":"Only title"}';

      final result = AiProcessResult.fromRawResponse(raw);

      expect(result.isSuccess, isFalse);
      expect(result.error, contains('refined text'));
    });
  });
}
