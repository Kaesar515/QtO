import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_golden_suite.dart';

enum AiScenarioRuntimeVerdict {
  success,
  degraded,
  failure;

  String get wireValue => switch (this) {
        AiScenarioRuntimeVerdict.success => 'success',
        AiScenarioRuntimeVerdict.degraded => 'degraded',
        AiScenarioRuntimeVerdict.failure => 'failure',
      };
}

enum AiScenarioQualityVerdict {
  pass,
  fail,
  blocked;

  String get wireValue => switch (this) {
        AiScenarioQualityVerdict.pass => 'pass',
        AiScenarioQualityVerdict.fail => 'fail',
        AiScenarioQualityVerdict.blocked => 'blocked',
      };
}

enum AiScenarioFailureClass {
  none,
  runtimeTimeout,
  runtimeCancelled,
  runtimeFailure,
  invalidOutput,
  missingRefinedText,
  missingExpectedSuggestion,
  unexpectedSuggestion,
  missingTitle,
  missingCategory,
  missingLabel,
  actionableDowngradedToPassive,
  labelOnlyActionable,
  missingExpectedTask,
  missingExpectedEvent,
  missingExpectedRoutine,
  originalMutation,
  wrongLane,
  promptLeak,
  helperFalseEvent;

  String get wireValue => switch (this) {
        AiScenarioFailureClass.none => 'none',
        AiScenarioFailureClass.runtimeTimeout => 'runtime_timeout',
        AiScenarioFailureClass.runtimeCancelled => 'runtime_cancelled',
        AiScenarioFailureClass.runtimeFailure => 'runtime_failure',
        AiScenarioFailureClass.invalidOutput => 'invalid_output',
        AiScenarioFailureClass.missingRefinedText => 'missing_refined_text',
        AiScenarioFailureClass.missingExpectedSuggestion =>
          'missing_expected_suggestion',
        AiScenarioFailureClass.unexpectedSuggestion => 'unexpected_suggestion',
        AiScenarioFailureClass.missingTitle => 'missing_title',
        AiScenarioFailureClass.missingCategory => 'missing_category',
        AiScenarioFailureClass.missingLabel => 'missing_label',
        AiScenarioFailureClass.actionableDowngradedToPassive =>
          'actionable_downgraded_to_passive',
        AiScenarioFailureClass.labelOnlyActionable => 'label_only_actionable',
        AiScenarioFailureClass.missingExpectedTask => 'missing_expected_task',
        AiScenarioFailureClass.missingExpectedEvent => 'missing_expected_event',
        AiScenarioFailureClass.missingExpectedRoutine =>
          'missing_expected_routine',
        AiScenarioFailureClass.originalMutation => 'original_mutation',
        AiScenarioFailureClass.wrongLane => 'wrong_lane',
        AiScenarioFailureClass.promptLeak => 'prompt_leak',
        AiScenarioFailureClass.helperFalseEvent => 'helper_false_event',
      };
}

class AiScenarioEvaluation {
  const AiScenarioEvaluation({
    required this.runtimeVerdict,
    required this.qualityVerdict,
    required this.stageReached,
    required this.usedLane,
    required this.primaryFailureClass,
    required this.runtimeFailureClasses,
    required this.qualityFailureClasses,
  });

  final AiScenarioRuntimeVerdict runtimeVerdict;
  final AiScenarioQualityVerdict qualityVerdict;
  final String stageReached;
  final AiGoldenNoteLane usedLane;
  final AiScenarioFailureClass primaryFailureClass;
  final List<AiScenarioFailureClass> runtimeFailureClasses;
  final List<AiScenarioFailureClass> qualityFailureClasses;

  bool get passesCertification =>
      runtimeVerdict == AiScenarioRuntimeVerdict.success &&
      qualityVerdict == AiScenarioQualityVerdict.pass;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'runtimeVerdict': runtimeVerdict.wireValue,
      'qualityVerdict': qualityVerdict.wireValue,
      'stageReached': stageReached,
      'usedLane': usedLane.wireValue,
      'primaryFailureClass': primaryFailureClass.wireValue,
      'runtimeFailureClasses': runtimeFailureClasses
          .map((item) => item.wireValue)
          .toList(growable: false),
      'qualityFailureClasses': qualityFailureClasses
          .map((item) => item.wireValue)
          .toList(growable: false),
      'passesCertification': passesCertification,
    };
  }
}

class AiScenarioEvaluationSummary {
  const AiScenarioEvaluationSummary({
    required this.runtimeCounts,
    required this.qualityCounts,
  });

  final Map<AiScenarioRuntimeVerdict, int> runtimeCounts;
  final Map<AiScenarioQualityVerdict, int> qualityCounts;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'runtime': {
        for (final entry in runtimeCounts.entries)
          entry.key.wireValue: entry.value,
      },
      'quality': {
        for (final entry in qualityCounts.entries)
          entry.key.wireValue: entry.value,
      },
    };
  }
}

AiScenarioEvaluation evaluateAiScenarioCase({
  required AiGoldenNoteLane expectedLane,
  required AiGoldenNoteMinimumOutcome minimumOutcome,
  required String aiStatus,
  required String refinedText,
  required int suggestionCount,
  int? actionableSuggestionCount,
  required String? noteIntentClass,
  required String? jobStage,
  required List<String> flowHistory,
  required List<String> flags,
}) {
  final effectiveActionableSuggestionCount =
      actionableSuggestionCount ?? suggestionCount;
  final usedLane = inferAiScenarioUsedLane(
    expectedLane: expectedLane,
    noteIntentClass: noteIntentClass,
    suggestionCount: suggestionCount,
    actionableSuggestionCount: effectiveActionableSuggestionCount,
    flowHistory: flowHistory,
  );
  final stageReached = inferAiScenarioStageReached(
    aiStatus: aiStatus,
    jobStage: jobStage,
    flowHistory: flowHistory,
  );

  final runtimeFailureClasses = _runtimeFailureClasses(
    aiStatus: aiStatus,
    jobStage: jobStage,
    refinedText: refinedText,
    flags: flags,
  );
  final runtimeVerdict = _runtimeVerdict(
    aiStatus: aiStatus,
    refinedText: refinedText,
    runtimeFailureClasses: runtimeFailureClasses,
  );

  final qualityFailureClasses = _qualityFailureClasses(
    expectedLane: expectedLane,
    usedLane: usedLane,
    minimumOutcome: minimumOutcome,
    refinedText: refinedText,
    suggestionCount: suggestionCount,
    actionableSuggestionCount: effectiveActionableSuggestionCount,
    flags: flags,
  );
  final qualityVerdict = _qualityVerdict(
    minimumOutcome: minimumOutcome,
    refinedText: refinedText,
    suggestionCount: suggestionCount,
    runtimeVerdict: runtimeVerdict,
    qualityFailureClasses: qualityFailureClasses,
  );

  return AiScenarioEvaluation(
    runtimeVerdict: runtimeVerdict,
    qualityVerdict: qualityVerdict,
    stageReached: stageReached,
    usedLane: usedLane,
    primaryFailureClass: _primaryFailureClass(
      runtimeFailureClasses: runtimeFailureClasses,
      qualityFailureClasses: qualityFailureClasses,
    ),
    runtimeFailureClasses: runtimeFailureClasses,
    qualityFailureClasses: qualityFailureClasses,
  );
}

AiScenarioEvaluationSummary summarizeAiScenarioEvaluations(
  Iterable<AiScenarioEvaluation> evaluations,
) {
  final runtimeCounts = <AiScenarioRuntimeVerdict, int>{
    for (final verdict in AiScenarioRuntimeVerdict.values) verdict: 0,
  };
  final qualityCounts = <AiScenarioQualityVerdict, int>{
    for (final verdict in AiScenarioQualityVerdict.values) verdict: 0,
  };
  for (final evaluation in evaluations) {
    runtimeCounts.update(
      evaluation.runtimeVerdict,
      (count) => count + 1,
    );
    qualityCounts.update(
      evaluation.qualityVerdict,
      (count) => count + 1,
    );
  }
  return AiScenarioEvaluationSummary(
    runtimeCounts: runtimeCounts,
    qualityCounts: qualityCounts,
  );
}

AiGoldenNoteLane inferAiScenarioUsedLane({
  required AiGoldenNoteLane expectedLane,
  required String? noteIntentClass,
  required int suggestionCount,
  int? actionableSuggestionCount,
  required List<String> flowHistory,
}) {
  final effectiveActionableSuggestionCount =
      actionableSuggestionCount ?? suggestionCount;
  if (noteIntentClass == 'explicit_command') {
    return AiGoldenNoteLane.explicitCommand;
  }
  if (_flowContains(flowHistory, 'action_extract')) {
    return AiGoldenNoteLane.mixedStaged;
  }
  if (_flowContains(flowHistory, 'refine_only') &&
      effectiveActionableSuggestionCount > 0) {
    return AiGoldenNoteLane.simpleActionable;
  }
  if (_flowContains(flowHistory, 'refine_only') ||
      effectiveActionableSuggestionCount == 0) {
    return AiGoldenNoteLane.passiveRefineOnly;
  }
  return expectedLane;
}

String inferAiScenarioStageReached({
  required String aiStatus,
  required String? jobStage,
  required List<String> flowHistory,
}) {
  final stage = jobStage?.trim();
  if (stage != null && stage.isNotEmpty) {
    return stage;
  }
  const orderedTokens = <String>[
    'persisting_success',
    'persisting_failure',
    'persisting_partial',
    'action_extract',
    'refine_only',
    'inference',
    'processing',
    'starting',
    'queued',
  ];
  for (final token in orderedTokens) {
    if (_flowContains(flowHistory, token)) {
      return token;
    }
  }
  return aiStatus;
}

List<AiScenarioFailureClass> _runtimeFailureClasses({
  required String aiStatus,
  required String? jobStage,
  required String refinedText,
  required List<String> flags,
}) {
  final failures = <AiScenarioFailureClass>[];
  final stage = (jobStage ?? '').trim();
  if (stage == 'timeout' || flags.contains('timeout_or_cancelled')) {
    failures.add(AiScenarioFailureClass.runtimeTimeout);
  } else if (stage == 'cancelled') {
    failures.add(AiScenarioFailureClass.runtimeCancelled);
  } else if (stage == 'parse') {
    failures.add(AiScenarioFailureClass.invalidOutput);
  } else if (aiStatus != AiNoteStatus.succeeded) {
    failures.add(AiScenarioFailureClass.runtimeFailure);
  }
  if (failures.isEmpty &&
      aiStatus != AiNoteStatus.succeeded &&
      refinedText.trim().isEmpty) {
    failures.add(AiScenarioFailureClass.runtimeFailure);
  }
  return failures;
}

AiScenarioRuntimeVerdict _runtimeVerdict({
  required String aiStatus,
  required String refinedText,
  required List<AiScenarioFailureClass> runtimeFailureClasses,
}) {
  if (runtimeFailureClasses.isEmpty && aiStatus == AiNoteStatus.succeeded) {
    return AiScenarioRuntimeVerdict.success;
  }
  if (refinedText.trim().isNotEmpty) {
    return AiScenarioRuntimeVerdict.degraded;
  }
  return AiScenarioRuntimeVerdict.failure;
}

List<AiScenarioFailureClass> _qualityFailureClasses({
  required AiGoldenNoteLane expectedLane,
  required AiGoldenNoteLane usedLane,
  required AiGoldenNoteMinimumOutcome minimumOutcome,
  required String refinedText,
  required int suggestionCount,
  required int actionableSuggestionCount,
  required List<String> flags,
}) {
  final failures = <AiScenarioFailureClass>[];
  if (usedLane != expectedLane) {
    failures.add(AiScenarioFailureClass.wrongLane);
  }
  if (flags.contains('original_changed')) {
    failures.add(AiScenarioFailureClass.originalMutation);
  }
  if (flags.contains('prompt_leak')) {
    failures.add(AiScenarioFailureClass.promptLeak);
  }
  if (flags.contains('helper_style_false_event')) {
    failures.add(AiScenarioFailureClass.helperFalseEvent);
  }
  if (flags.contains('missing_title')) {
    failures.add(AiScenarioFailureClass.missingTitle);
  }
  if (flags.contains('missing_primary_category')) {
    failures.add(AiScenarioFailureClass.missingCategory);
  }
  if (flags.contains('missing_label_suggestion')) {
    failures.add(AiScenarioFailureClass.missingLabel);
  }
  if (flags.contains('actionable_downgraded_to_passive')) {
    failures.add(AiScenarioFailureClass.actionableDowngradedToPassive);
  }
  if (flags.contains('label_only_actionable')) {
    failures.add(AiScenarioFailureClass.labelOnlyActionable);
  }
  if (flags.contains('missing_expected_task')) {
    failures.add(AiScenarioFailureClass.missingExpectedTask);
  }
  if (flags.contains('missing_expected_event')) {
    failures.add(AiScenarioFailureClass.missingExpectedEvent);
  }
  if (flags.contains('missing_expected_routine')) {
    failures.add(AiScenarioFailureClass.missingExpectedRoutine);
  }
  if (refinedText.trim().isEmpty) {
    failures.add(AiScenarioFailureClass.missingRefinedText);
  }
  if (flags.contains('missing_expected_suggestion') ||
      flags.contains('missing_explicit_command_suggestion')) {
    failures.add(AiScenarioFailureClass.missingExpectedSuggestion);
  }
  if (flags.contains('unexpected_suggestion') ||
      flags.contains('unwanted_action')) {
    failures.add(AiScenarioFailureClass.unexpectedSuggestion);
  }

  if (minimumOutcome == AiGoldenNoteMinimumOutcome.noteOnlyRefinement &&
      actionableSuggestionCount > 0 &&
      !failures.contains(AiScenarioFailureClass.unexpectedSuggestion)) {
    failures.add(AiScenarioFailureClass.unexpectedSuggestion);
  }
  if (minimumOutcome != AiGoldenNoteMinimumOutcome.noteOnlyRefinement &&
      actionableSuggestionCount == 0 &&
      !failures.contains(AiScenarioFailureClass.missingExpectedSuggestion)) {
    failures.add(AiScenarioFailureClass.missingExpectedSuggestion);
  }
  return failures;
}

AiScenarioQualityVerdict _qualityVerdict({
  required AiGoldenNoteMinimumOutcome minimumOutcome,
  required String refinedText,
  required int suggestionCount,
  required AiScenarioRuntimeVerdict runtimeVerdict,
  required List<AiScenarioFailureClass> qualityFailureClasses,
}) {
  if (qualityFailureClasses.isNotEmpty) {
    return AiScenarioQualityVerdict.fail;
  }

  final hasQualitySignal = switch (minimumOutcome) {
    AiGoldenNoteMinimumOutcome.noteOnlyRefinement =>
      refinedText.trim().isNotEmpty,
    AiGoldenNoteMinimumOutcome.actionableSuggestions ||
    AiGoldenNoteMinimumOutcome.explicitCommandRouting =>
      refinedText.trim().isNotEmpty || suggestionCount > 0,
  };
  if (hasQualitySignal) {
    return AiScenarioQualityVerdict.pass;
  }
  if (runtimeVerdict == AiScenarioRuntimeVerdict.failure) {
    return AiScenarioQualityVerdict.blocked;
  }
  return AiScenarioQualityVerdict.fail;
}

AiScenarioFailureClass _primaryFailureClass({
  required List<AiScenarioFailureClass> runtimeFailureClasses,
  required List<AiScenarioFailureClass> qualityFailureClasses,
}) {
  if (runtimeFailureClasses.isNotEmpty) {
    return runtimeFailureClasses.first;
  }
  if (qualityFailureClasses.isNotEmpty) {
    for (final failure in const <AiScenarioFailureClass>[
      AiScenarioFailureClass.missingExpectedTask,
      AiScenarioFailureClass.missingExpectedEvent,
      AiScenarioFailureClass.missingExpectedRoutine,
      AiScenarioFailureClass.missingExpectedSuggestion,
      AiScenarioFailureClass.labelOnlyActionable,
      AiScenarioFailureClass.actionableDowngradedToPassive,
      AiScenarioFailureClass.invalidOutput,
      AiScenarioFailureClass.missingRefinedText,
      AiScenarioFailureClass.unexpectedSuggestion,
      AiScenarioFailureClass.originalMutation,
      AiScenarioFailureClass.promptLeak,
      AiScenarioFailureClass.helperFalseEvent,
      AiScenarioFailureClass.wrongLane,
      AiScenarioFailureClass.missingTitle,
      AiScenarioFailureClass.missingCategory,
      AiScenarioFailureClass.missingLabel,
    ]) {
      if (qualityFailureClasses.contains(failure)) {
        return failure;
      }
    }
    return qualityFailureClasses.first;
  }
  return AiScenarioFailureClass.none;
}

bool _flowContains(List<String> flowHistory, String token) {
  return flowHistory.any((item) => item.contains(token));
}
