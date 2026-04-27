import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_note_golden_suite.dart';
import 'package:mind_flow/ai/application/ai_note_quality_evaluator.dart';

void main() {
  group('evaluateAiScenarioCase', () {
    test('records runtime success but quality failure separately', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.passiveRefineOnly,
        minimumOutcome: AiGoldenNoteMinimumOutcome.noteOnlyRefinement,
        aiStatus: 'succeeded',
        refinedText: 'Buy milk.',
        suggestionCount: 1,
        noteIntentClass: 'passive_note',
        jobStage: null,
        flowHistory: const <String>[
          'created',
          'active:refine_only',
          'final:succeeded'
        ],
        flags: const <String>['unexpected_suggestion'],
      );

      expect(evaluation.runtimeVerdict, AiScenarioRuntimeVerdict.success);
      expect(evaluation.qualityVerdict, AiScenarioQualityVerdict.fail);
      expect(
        evaluation.primaryFailureClass,
        AiScenarioFailureClass.unexpectedSuggestion,
      );
      expect(
        evaluation.qualityFailureClasses,
        contains(AiScenarioFailureClass.unexpectedSuggestion),
      );
      expect(evaluation.passesCertification, isFalse);
    });

    test('records runtime degradation while still passing quality', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.passiveRefineOnly,
        minimumOutcome: AiGoldenNoteMinimumOutcome.noteOnlyRefinement,
        aiStatus: 'failed',
        refinedText: 'Short journal note cleaned up.',
        suggestionCount: 0,
        noteIntentClass: 'passive_note',
        jobStage: 'cancelled',
        flowHistory: const <String>[
          'created',
          'active:refine_only',
          'persisting_partial',
          'final:failed',
        ],
        flags: const <String>['ai_failed'],
      );

      expect(evaluation.runtimeVerdict, AiScenarioRuntimeVerdict.degraded);
      expect(evaluation.qualityVerdict, AiScenarioQualityVerdict.pass);
      expect(
        evaluation.primaryFailureClass,
        AiScenarioFailureClass.runtimeCancelled,
      );
      expect(evaluation.passesCertification, isFalse);
    });

    test('infers used lane from observed staged flow', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.mixedStaged,
        minimumOutcome: AiGoldenNoteMinimumOutcome.actionableSuggestions,
        aiStatus: 'succeeded',
        refinedText: 'Call the dentist and buy milk.',
        suggestionCount: 2,
        noteIntentClass: 'actionable_mixed',
        jobStage: null,
        flowHistory: const <String>[
          'created',
          'active:refine_only',
          'active:action_extract',
          'persisting_success',
          'final:succeeded',
        ],
        flags: const <String>[],
      );

      expect(evaluation.usedLane, AiGoldenNoteLane.mixedStaged);
      expect(evaluation.stageReached, 'persisting_success');
      expect(evaluation.runtimeVerdict, AiScenarioRuntimeVerdict.success);
      expect(evaluation.qualityVerdict, AiScenarioQualityVerdict.pass);
      expect(evaluation.passesCertification, isTrue);
    });

    test('does not count label-only suggestions as actionable output', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.passiveRefineOnly,
        minimumOutcome: AiGoldenNoteMinimumOutcome.noteOnlyRefinement,
        aiStatus: 'succeeded',
        refinedText: 'Blue note.',
        suggestionCount: 1,
        actionableSuggestionCount: 0,
        noteIntentClass: 'passive_note',
        jobStage: null,
        flowHistory: const <String>[
          'created',
          'active:refine_only',
          'final:succeeded',
        ],
        flags: const <String>[],
      );

      expect(evaluation.usedLane, AiGoldenNoteLane.passiveRefineOnly);
      expect(evaluation.qualityVerdict, AiScenarioQualityVerdict.pass);
    });

    test('fails missing title category and label invariants', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.passiveRefineOnly,
        minimumOutcome: AiGoldenNoteMinimumOutcome.noteOnlyRefinement,
        aiStatus: 'succeeded',
        refinedText: 'Blue note.',
        suggestionCount: 0,
        actionableSuggestionCount: 0,
        noteIntentClass: 'passive_note',
        jobStage: null,
        flowHistory: const <String>[
          'created',
          'active:refine_only',
          'final:succeeded',
        ],
        flags: const <String>[
          'missing_title',
          'missing_primary_category',
          'missing_label_suggestion',
        ],
      );

      expect(evaluation.qualityVerdict, AiScenarioQualityVerdict.fail);
      expect(
        evaluation.qualityFailureClasses,
        containsAll(<AiScenarioFailureClass>[
          AiScenarioFailureClass.missingTitle,
          AiScenarioFailureClass.missingCategory,
          AiScenarioFailureClass.missingLabel,
        ]),
      );
    });

    test('maps action recall flags to specific quality failures', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.mixedStaged,
        minimumOutcome: AiGoldenNoteMinimumOutcome.actionableSuggestions,
        aiStatus: 'succeeded',
        refinedText: 'Synthetic actionable note.',
        suggestionCount: 1,
        actionableSuggestionCount: 0,
        noteIntentClass: 'passive_note',
        jobStage: null,
        flowHistory: const <String>['queued', 'refine_only'],
        flags: const <String>[
          'actionable_downgraded_to_passive',
          'label_only_actionable',
          'missing_expected_task',
          'missing_expected_event',
          'missing_expected_routine',
        ],
      );

      expect(evaluation.qualityVerdict, AiScenarioQualityVerdict.fail);
      expect(
        evaluation.qualityFailureClasses,
        containsAll(<AiScenarioFailureClass>[
          AiScenarioFailureClass.actionableDowngradedToPassive,
          AiScenarioFailureClass.labelOnlyActionable,
          AiScenarioFailureClass.missingExpectedTask,
          AiScenarioFailureClass.missingExpectedEvent,
          AiScenarioFailureClass.missingExpectedRoutine,
        ]),
      );
    });

    test('prioritizes missing expected task over generic title failures', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.mixedStaged,
        minimumOutcome: AiGoldenNoteMinimumOutcome.actionableSuggestions,
        aiStatus: 'succeeded',
        refinedText: 'Call Noor tomorrow morning.',
        suggestionCount: 1,
        actionableSuggestionCount: 0,
        noteIntentClass: 'actionable_mixed',
        jobStage: null,
        flowHistory: const <String>[
          'created',
          'active:refine_only',
          'active:action_extract',
          'final:succeeded',
        ],
        flags: const <String>[
          'missing_title',
          'missing_primary_category',
          'missing_expected_task',
          'label_only_actionable',
        ],
      );

      expect(evaluation.qualityVerdict, AiScenarioQualityVerdict.fail);
      expect(
        evaluation.primaryFailureClass,
        AiScenarioFailureClass.missingExpectedTask,
      );
    });

    test('keeps runtime failures above quality failures', () {
      final evaluation = evaluateAiScenarioCase(
        expectedLane: AiGoldenNoteLane.mixedStaged,
        minimumOutcome: AiGoldenNoteMinimumOutcome.actionableSuggestions,
        aiStatus: 'failed',
        refinedText: '',
        suggestionCount: 0,
        actionableSuggestionCount: 0,
        noteIntentClass: 'actionable_mixed',
        jobStage: 'timeout',
        flowHistory: const <String>[
          'created',
          'active:refine_only',
          'active:action_extract',
          'final:failed',
        ],
        flags: const <String>[
          'missing_title',
          'missing_expected_event',
        ],
      );

      expect(
        evaluation.primaryFailureClass,
        AiScenarioFailureClass.runtimeTimeout,
      );
    });
  });
}
