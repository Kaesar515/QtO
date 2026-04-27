import 'dart:convert';

import 'package:flutter/services.dart';

const String aiNoteGoldenSuiteAsset = 'assets/dev/ai_note_golden_suite.json';
const int aiNoteGoldenSuiteMinCaseCount = 30;
const int aiNoteGoldenSuiteMaxCaseCount = 50;

enum AiGoldenNoteLane {
  passiveRefineOnly,
  simpleActionable,
  mixedStaged,
  explicitCommand;

  String get wireValue => switch (this) {
        AiGoldenNoteLane.passiveRefineOnly => 'passive_refine_only',
        AiGoldenNoteLane.simpleActionable => 'simple_actionable',
        AiGoldenNoteLane.mixedStaged => 'mixed_staged',
        AiGoldenNoteLane.explicitCommand => 'explicit_command',
      };

  static AiGoldenNoteLane parse(String raw) {
    for (final value in AiGoldenNoteLane.values) {
      if (value.wireValue == raw) {
        return value;
      }
    }
    throw FormatException('Unknown golden-note lane: $raw');
  }
}

enum AiGoldenNoteMinimumOutcome {
  noteOnlyRefinement,
  actionableSuggestions,
  explicitCommandRouting;

  String get wireValue => switch (this) {
        AiGoldenNoteMinimumOutcome.noteOnlyRefinement => 'note_only_refinement',
        AiGoldenNoteMinimumOutcome.actionableSuggestions =>
          'actionable_suggestions',
        AiGoldenNoteMinimumOutcome.explicitCommandRouting =>
          'explicit_command_routing',
      };

  static AiGoldenNoteMinimumOutcome parse(String raw) {
    for (final value in AiGoldenNoteMinimumOutcome.values) {
      if (value.wireValue == raw) {
        return value;
      }
    }
    throw FormatException('Unknown golden-note minimum outcome: $raw');
  }
}

class AiGoldenNoteCase {
  const AiGoldenNoteCase({
    required this.id,
    required this.language,
    required this.category,
    required this.expectedLane,
    required this.minimumOutcome,
    required this.inputText,
    required this.expectedChecks,
    this.ocrText,
  });

  final String id;
  final String language;
  final String category;
  final AiGoldenNoteLane expectedLane;
  final AiGoldenNoteMinimumOutcome minimumOutcome;
  final String inputText;
  final String? ocrText;
  final List<String> expectedChecks;

  bool get usesOcr => (ocrText?.trim().isNotEmpty ?? false);

  String get noteTextForRun {
    final ocr = ocrText?.trim();
    if (ocr == null || ocr.isEmpty) {
      return inputText;
    }
    return '$inputText\n\nScenario OCR:\n$ocr';
  }

  factory AiGoldenNoteCase.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim() ?? '';
    final language = json['language']?.toString().trim() ?? '';
    final category = json['category']?.toString().trim() ?? '';
    final inputText = json['input_text']?.toString() ?? '';
    final expectedLaneRaw = json['expected_lane']?.toString().trim() ?? '';
    final minimumOutcomeRaw = json['minimum_outcome']?.toString().trim() ?? '';
    final expectedChecks =
        (json['expected_checks'] as List<dynamic>? ?? const <dynamic>[])
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty)
            .toList(growable: false);
    if (id.isEmpty ||
        language.isEmpty ||
        category.isEmpty ||
        inputText.trim().isEmpty ||
        expectedLaneRaw.isEmpty ||
        minimumOutcomeRaw.isEmpty) {
      throw FormatException(
        'Golden-note case is missing required fields: ${json['id'] ?? 'unknown'}',
      );
    }
    return AiGoldenNoteCase(
      id: id,
      language: language,
      category: category,
      expectedLane: AiGoldenNoteLane.parse(expectedLaneRaw),
      minimumOutcome: AiGoldenNoteMinimumOutcome.parse(minimumOutcomeRaw),
      inputText: inputText,
      ocrText: json['ocr_text']?.toString(),
      expectedChecks: expectedChecks,
    );
  }
}

class AiGoldenNoteSuiteSummary {
  const AiGoldenNoteSuiteSummary({
    required this.caseCount,
    required this.ocrCaseCount,
    required this.laneCounts,
  });

  final int caseCount;
  final int ocrCaseCount;
  final Map<AiGoldenNoteLane, int> laneCounts;
}

Future<List<AiGoldenNoteCase>> loadAiGoldenNoteSuiteFromAsset({
  AssetBundle? bundle,
}) async {
  final raw = await (bundle ?? rootBundle).loadString(aiNoteGoldenSuiteAsset);
  return parseAiGoldenNoteSuiteJson(raw);
}

List<AiGoldenNoteCase> parseAiGoldenNoteSuiteJson(String rawJson) {
  final decoded = jsonDecode(rawJson);
  if (decoded is! List) {
    throw const FormatException(
      'Golden-note suite asset must be a JSON list.',
    );
  }
  return decoded
      .whereType<Map<String, dynamic>>()
      .map(AiGoldenNoteCase.fromJson)
      .toList(growable: false);
}

AiGoldenNoteSuiteSummary summarizeAiGoldenNoteSuite(
  Iterable<AiGoldenNoteCase> cases,
) {
  final laneCounts = <AiGoldenNoteLane, int>{
    for (final lane in AiGoldenNoteLane.values) lane: 0,
  };
  var caseCount = 0;
  var ocrCaseCount = 0;
  for (final item in cases) {
    caseCount++;
    laneCounts.update(item.expectedLane, (count) => count + 1);
    if (item.usesOcr) {
      ocrCaseCount++;
    }
  }
  return AiGoldenNoteSuiteSummary(
    caseCount: caseCount,
    ocrCaseCount: ocrCaseCount,
    laneCounts: laneCounts,
  );
}

List<String> validateAiGoldenNoteSuite(
  Iterable<AiGoldenNoteCase> cases,
) {
  final issues = <String>[];
  final seenIds = <String>{};
  var checklistCoverageCount = 0;
  var explicitCommandCount = 0;
  var multilineExplicitCommandCount = 0;
  var eventBearingCoverageCount = 0;
  for (final item in cases) {
    if (!seenIds.add(item.id)) {
      issues.add('Duplicate golden-note case id: ${item.id}');
    }
    if (item.expectedChecks.isEmpty) {
      issues.add('Golden-note case has no expected checks: ${item.id}');
    }
    final category = item.category.toLowerCase();
    if (category.contains('checklist') || item.inputText.contains('- [') || item.inputText.contains('- [x]')) {
      checklistCoverageCount++;
    }
    if (item.expectedLane == AiGoldenNoteLane.explicitCommand) {
      explicitCommandCount++;
      if (item.inputText.contains('\n')) {
        multilineExplicitCommandCount++;
      }
    }
    if (item.expectedChecks.contains('event_ok')) {
      eventBearingCoverageCount++;
    }
  }

  final summary = summarizeAiGoldenNoteSuite(cases);
  if (summary.caseCount < aiNoteGoldenSuiteMinCaseCount ||
      summary.caseCount > aiNoteGoldenSuiteMaxCaseCount) {
    issues.add(
      'Golden-note suite should contain $aiNoteGoldenSuiteMinCaseCount-$aiNoteGoldenSuiteMaxCaseCount cases, found ${summary.caseCount}.',
    );
  }
  for (final lane in AiGoldenNoteLane.values) {
    if ((summary.laneCounts[lane] ?? 0) == 0) {
      issues.add(
          'Golden-note suite is missing lane coverage for ${lane.wireValue}.');
    }
  }
  if (summary.ocrCaseCount == 0) {
    issues.add('Golden-note suite is missing OCR-assisted cases.');
  }
  if (summary.ocrCaseCount < 3) {
    issues.add(
      'Golden-note suite should contain at least 3 OCR-assisted cases, found ${summary.ocrCaseCount}.',
    );
  }
  if (checklistCoverageCount < 2) {
    issues.add(
      'Golden-note suite should contain at least 2 checklist/todo cases, found $checklistCoverageCount.',
    );
  }
  if (explicitCommandCount < 4) {
    issues.add(
      'Golden-note suite should contain at least 4 explicit-command cases, found $explicitCommandCount.',
    );
  }
  if (multilineExplicitCommandCount == 0) {
    issues.add(
      'Golden-note suite is missing multiline explicit-command coverage.',
    );
  }
  if (eventBearingCoverageCount < 4) {
    issues.add(
      'Golden-note suite should contain at least 4 event-bearing cases, found $eventBearingCoverageCount.',
    );
  }
  return issues;
}
