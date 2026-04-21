import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_process_result.dart';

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
  });
}
