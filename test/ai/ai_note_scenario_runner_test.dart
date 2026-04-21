import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_note_golden_suite.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_mode.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';

void main() {
  group('AiScenarioRunMode', () {
    test('uses clear settings labels and analytics values', () {
      expect(
        AiScenarioRunMode.smokeSequential.settingsTitle,
        'Run AI Scenario Smoke Test',
      );
      expect(
        AiScenarioRunMode.coverageSequential.analyticsValue,
        'coverage_sequential',
      );
      expect(
        AiScenarioRunMode.loadWaves.settingsTitle,
        'Run AI Scenario Load Test',
      );
      expect(AiScenarioRunMode.loadWaves.isLoad, isTrue);
    });
  });

  group('planAiScenarioLoadGuard', () {
    test('keeps a short base cooldown for a calm wave', () {
      final decision = planAiScenarioLoadGuard(
        drainMs: 9000,
        maxQueueDepthSeen: 1,
        maxActiveElapsedMs: 12000,
      );

      expect(decision.reason, 'normal_pacing');
      expect(decision.cooldown, aiScenarioLoadBaseCooldown);
      expect(decision.heatGuardTriggered, isFalse);
    });

    test('adds pressure cooldown before heat guard thresholds', () {
      final decision = planAiScenarioLoadGuard(
        drainMs: 36000,
        maxQueueDepthSeen: 3,
        maxActiveElapsedMs: 22000,
      );

      expect(decision.reason, 'queue_pressure');
      expect(decision.cooldown, aiScenarioLoadPressureCooldown);
      expect(decision.heatGuardTriggered, isFalse);
    });

    test('triggers heat guard for very long drains', () {
      final decision = planAiScenarioLoadGuard(
        drainMs: 120000,
        maxQueueDepthSeen: 4,
        maxActiveElapsedMs: 95000,
      );

      expect(decision.reason, 'heat_guard');
      expect(decision.cooldown, aiScenarioLoadHeatCooldown);
      expect(decision.heatGuardTriggered, isTrue);
    });
  });

  group('AiScenarioResult', () {
    test('exports wave and backend metadata in report payloads', () {
      const scenario = AiNoteScenario(
        id: 'tiny_note',
        language: 'en',
        category: 'task',
        inputText: 'Buy milk',
        expected: <String>['refined_text'],
      );
      const result = AiScenarioResult(
        scenario: scenario,
        noteId: 7,
        noteRevision: 3,
        aiStatus: 'succeeded',
        aiError: null,
        refinedText: 'Buy milk.',
        primaryKind: 'task',
        primaryCategory: 'shopping',
        confidence: 0.9,
        suggestionCount: 1,
        waveNumber: 2,
        backendType: 'llama_vulkan',
        jobStage: null,
        jobError: null,
        processingMs: 1400,
        flowHistory: <String>['created', 'wave_2_enqueued', 'final:succeeded'],
        flags: <String>[],
      );

      expect(result.toLogJson()['waveNumber'], 2);
      expect(result.toLogJson()['backendType'], 'llama_vulkan');
      expect(
        result.toLogJson()['expectedLane'],
        AiGoldenNoteLane.mixedStaged.wireValue,
      );
      expect(
        result.toLogJson()['minimumOutcome'],
        AiGoldenNoteMinimumOutcome.actionableSuggestions.wireValue,
      );
      expect(result.toReportJson()['syntheticInput'], 'Buy milk');
      expect(result.toReportJson()['refinedText'], 'Buy milk.');
    });
  });
}
