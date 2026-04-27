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

    test('includes checklist, multiline explicit-command, OCR, and event depth',
        () {
      final raw =
          File('assets/dev/ai_note_golden_suite.json').readAsStringSync();
      final cases = parseAiGoldenNoteSuiteJson(raw);

      final checklistCases = cases
          .where((item) =>
              item.category.contains('checklist') ||
              item.inputText.contains('- ['))
          .toList(growable: false);
      final multilineExplicitCases = cases
          .where((item) =>
              item.expectedLane == AiGoldenNoteLane.explicitCommand &&
              item.inputText.contains('\n'))
          .toList(growable: false);
      final eventCases = cases
          .where((item) => item.expectedChecks.contains('event_ok'))
          .toList(growable: false);

      expect(checklistCases.length, greaterThanOrEqualTo(2));
      expect(multilineExplicitCases, isNotEmpty);
      expect(cases.where((item) => item.usesOcr).length, greaterThanOrEqualTo(3));
      expect(eventCases.length, greaterThanOrEqualTo(4));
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

    test('keeps multiline explicit-command and checklist metadata intact', () {
      final raw =
          File('assets/dev/ai_note_golden_suite.json').readAsStringSync();
      final cases = parseAiGoldenNoteSuiteJson(raw);
      final multilineExplicit = cases.firstWhere(
        (item) => item.id == 'explicit_multiline_task_command',
      );
      final checklist = cases.firstWhere(
        (item) => item.id == 'checklist_trip_prep',
      );

      expect(multilineExplicit.expectedLane, AiGoldenNoteLane.explicitCommand);
      expect(multilineExplicit.inputText, contains('\n'));
      expect(checklist.expectedChecks, contains('multi_task_ok'));
      expect(checklist.minimumOutcome,
          AiGoldenNoteMinimumOutcome.actionableSuggestions);
    });
  });
}
