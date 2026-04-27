import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/command_detector.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';

void main() {
  group('CommandDetector', () {
    final detector = CommandDetector();

    test('detects ai make task suffix', () {
      final result = detector.detect('Call landlord tomorrow ai make task');

      expect(result['content'], 'Call landlord tomorrow');
      expect(result['intent'], AiCommandIntent.makeTask);
    });

    test('detects mindflow add to calendar suffix', () {
      final result =
          detector.detect('Meet Sam Friday 5pm mindflow add to calendar');

      expect(result['content'], 'Meet Sam Friday 5pm');
      expect(result['intent'], AiCommandIntent.addToCalendar);
    });

    test('detects qto add to calendar suffix', () {
      final result = detector.detect('Meet Sam Friday 5pm qto add to calendar');

      expect(result['content'], 'Meet Sam Friday 5pm');
      expect(result['intent'], AiCommandIntent.addToCalendar);
    });

    test('detects ai make task prefix', () {
      final result = detector.detect('AI make task call landlord tomorrow');

      expect(result['content'], 'call landlord tomorrow');
      expect(result['intent'], AiCommandIntent.makeTask);
    });

    test('does not treat inline phrases as commands', () {
      final result = detector
          .detect('Need to document why we say ai make task in onboarding');

      expect(result['content'],
          'Need to document why we say ai make task in onboarding');
      expect(result['intent'], AiCommandIntent.none);
    });
  });
}
