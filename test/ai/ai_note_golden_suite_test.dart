import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_note_golden_suite.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';

void main() {
  group('parseAiGoldenNoteSuiteJson', () {
    test('parses lane and minimum-outcome metadata', () {
      final cases = parseAiGoldenNoteSuiteJson('''
[
  {
    "id": "tiny_task",
    "language": "en",
    "category": "tiny_task",
    "expected_lane": "simple_actionable",
    "minimum_outcome": "actionable_suggestions",
    "input_text": "buy milk",
    "expected_checks": ["refined_text", "task_ok"]
  }
]
''');

      expect(cases, hasLength(1));
      expect(cases.single.expectedLane, AiGoldenNoteLane.simpleActionable);
      expect(
        cases.single.minimumOutcome,
        AiGoldenNoteMinimumOutcome.actionableSuggestions,
      );
    });
  });

  group('golden suite asset', () {
    test('meets coverage and count requirements', () {
      final raw =
          File('assets/dev/ai_note_golden_suite.json').readAsStringSync();
      final cases = parseAiGoldenNoteSuiteJson(raw);
      final issues = validateAiGoldenNoteSuite(cases);
      final summary = summarizeAiGoldenNoteSuite(cases);

      expect(issues, isEmpty);
      expect(summary.caseCount, inInclusiveRange(30, 50));
      expect(summary.ocrCaseCount, greaterThan(0));
      for (final lane in AiGoldenNoteLane.values) {
        expect(summary.laneCounts[lane], greaterThan(0));
      }
    });

    test('maps suite cases into scenario metadata without losing lane truth',
        () {
      final raw =
          File('assets/dev/ai_note_golden_suite.json').readAsStringSync();
      final cases = parseAiGoldenNoteSuiteJson(raw);
      final explicit =
          cases.firstWhere((item) => item.id == 'explicit_task_command');
      final scenario = AiNoteScenario.fromGoldenCase(explicit);

      expect(scenario.expectedLane, AiGoldenNoteLane.explicitCommand);
      expect(
        scenario.minimumOutcome,
        AiGoldenNoteMinimumOutcome.explicitCommandRouting,
      );
      expect(scenario.expected, contains('explicit_command_path'));
    });
  });
}
