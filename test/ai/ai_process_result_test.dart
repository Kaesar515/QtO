import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/domain/entities/ai_suggestion_kind.dart';

void main() {
  group('AiProcessResult.fromRawResponse', () {
    test('parses fenced JSON responses', () {
      final result = AiProcessResult.fromRawResponse(
        '''
```json
{"refined_text":"Clean note","refined_title":"Title"}
```
''',
      );

      expect(result.isSuccess, isTrue);
      expect(result.refinedText, 'Clean note');
      expect(result.refinedTitle, 'Title');
    });

    test('recovers refined text from truncated structured output', () {
      final result = AiProcessResult.fromRawResponse(
        '{"refined_text":"Clean note","refined_title":"Title","suggestions":[{"kind":"task"',
      );

      expect(result.isSuccess, isTrue);
      expect(result.refinedText, 'Clean note');
      expect(result.refinedTitle, 'Title');
      expect(result.recoveredFromPartialResponse, isTrue);
    });

    test('keeps refined text and drops malformed truncated suggestions', () {
      final result = AiProcessResult.fromRawResponse(
        '{"refined_text":"Meeting tomorrow at 10. Call Diana.","suggestions":[{"kind":"event","title":"Meeting tomorrow at 10","category":"event","suggested_destination":"calendar","extracted_text":"meeting tomorrow at 10"},{"kind":"task","title":"Call Diana","category":"task","suggested_destination":"today","extracted_text":"call Diana"}',
      );

      expect(result.isSuccess, isTrue);
      expect(result.refinedText, 'Meeting tomorrow at 10. Call Diana.');
      expect(result.suggestions, isEmpty);
      expect(result.recoveredFromPartialResponse, isTrue);
    });

    test('parses bounded refine-pass action clauses and has_actions', () {
      final result = AiProcessResult.fromRawResponse(
        '''
{
  "refined_text":"Team meeting tomorrow at 10. Call Diana after it.",
  "refined_title":"Team meeting",
  "note_intent_class":"actionable_mixed",
  "primary_category":"work",
  "has_actions":true,
  "action_clauses":[
    {
      "kind_hint":"event",
      "source_text":"team meeting tomorrow at 10",
      "date_time_text":"tomorrow at 10",
      "location_text":"room B",
      "confidence":0.82
    },
    {
      "kind_hint":"task",
      "source_text":"call Diana after the meeting",
      "confidence":0.71
    }
  ]
}
''',
      );

      expect(result.isSuccess, isTrue);
      expect(result.hasActions, isTrue);
      expect(result.actionClauses, hasLength(2));
      expect(result.actionClauses.first.kindHint, AiSuggestionKind.event);
      expect(result.actionClauses.first.dateTimeText, 'tomorrow at 10');
      expect(result.actionClauses.first.locationText, 'room B');
      expect(result.actionClauses.last.kindHint, AiSuggestionKind.task);
    });

    test('caps refine-pass action clauses to bounded count and length', () {
      final longClause = List<String>.filled(220, 'a').join();
      final result = AiProcessResult.fromRawResponse(
        '''
{
  "refined_text":"Clean note",
  "refined_title":"Title",
  "note_intent_class":"actionable_mixed",
  "primary_category":"work",
  "has_actions":true,
  "action_clauses":[
    {"source_text":"$longClause","kind_hint":"task"},
    {"source_text":"two","kind_hint":"task"},
    {"source_text":"three","kind_hint":"task"},
    {"source_text":"four","kind_hint":"task"},
    {"source_text":"five","kind_hint":"task"},
    {"source_text":"six","kind_hint":"task"}
  ]
}
''',
      );

      expect(result.isSuccess, isTrue);
      expect(result.actionClauses, hasLength(5));
      expect(result.actionClauses.first.sourceText.length, 160);
    });

    test('parses compact template suggestions into existing draft shape', () {
      final result = AiProcessResult.fromRawResponse(
        '''
{
  "refined_text":"Team meeting tomorrow at 10. Call Diana after it.",
  "suggestions":[
    {
      "kind":"event",
      "title":"Team meeting",
      "date_text":"tomorrow",
      "time_text":"10:00",
      "location":"room B",
      "confidence":0.84
    },
    {
      "kind":"routine",
      "title":"Check passport folder",
      "repeat_text":"every evening",
      "confidence":0.66
    }
  ]
}
''',
      );

      expect(result.isSuccess, isTrue);
      expect(result.suggestions, hasLength(2));
      expect(result.suggestions.first.kind, AiSuggestionKind.event);
      expect(result.suggestions.first.details, contains('tomorrow'));
      expect(result.suggestions.first.extractedText, contains('10:00'));
      expect(result.suggestions.last.repeatPattern, 'every evening');
    });

    test('generic parser rejects suggestions-only action extraction output',
        () {
      final result = AiProcessResult.fromRawResponse(
        '''
{
  "suggestions":[
    {
      "kind":"task",
      "title":"Call Diana",
      "details":null,
      "date_text":null,
      "time_text":null,
      "duration_minutes":null,
      "location":null,
      "repeat_text":null,
      "confidence":0.74
    }
  ]
}
''',
      );

      expect(result.isSuccess, isFalse);
      expect(result.stage, 'parse');
      expect(result.error, 'AI output did not include refined text.');
    });
  });

  group('AiProcessResult.fromActionExtractionResponse', () {
    test('accepts suggestions-only action extraction output', () {
      final result = AiProcessResult.fromActionExtractionResponse(
        '''
{
  "suggestions":[
    {
      "kind":"task",
      "title":"Call Diana",
      "details":null,
      "date_text":null,
      "time_text":null,
      "duration_minutes":null,
      "location":null,
      "repeat_text":null,
      "confidence":0.74
    }
  ]
}
''',
      );

      expect(result.error, isNull);
      expect(result.suggestions, hasLength(1));
      expect(result.suggestions.single.kind, AiSuggestionKind.task);
      expect(result.refinedText, isNull);
      expect(result.recoveredFromPartialResponse, isFalse);
    });

    test('accepts compact scheduled event extraction output', () {
      final result = AiProcessResult.fromActionExtractionResponse(
        '''
{
  "suggestions":[
    {
      "kind":"event",
      "title":"Team meeting",
      "details":null,
      "date_text":"tomorrow",
      "time_text":"10:00",
      "duration_minutes":60,
      "location":"room B",
      "repeat_text":null,
      "confidence":0.84
    }
  ]
}
''',
      );

      expect(result.error, isNull);
      expect(result.suggestions, hasLength(1));
      expect(result.suggestions.single.kind, AiSuggestionKind.event);
      expect(result.suggestions.single.details, contains('tomorrow'));
      expect(result.suggestions.single.extractedText, contains('10:00'));
    });

    test('keeps salvaged compact suggestions from truncated extraction output',
        () {
      final result = AiProcessResult.fromActionExtractionResponse(
        '{"suggestions":[{"kind":"task","title":"Call Diana","confidence":0.74}',
      );

      expect(result.error, isNull);
      expect(result.suggestions, hasLength(1));
      expect(result.suggestions.single.kind, AiSuggestionKind.task);
      expect(result.recoveredFromPartialResponse, isTrue);
    });

    test('rejects malformed compact extraction output without suggestions', () {
      final result = AiProcessResult.fromActionExtractionResponse(
        '{"warnings":["partial"]',
      );

      expect(result.isSuccess, isFalse);
      expect(result.suggestions, isEmpty);
      expect(result.stage, 'parse');
    });
  });
}
