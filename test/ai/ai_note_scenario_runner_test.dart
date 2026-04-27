import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_note_golden_suite.dart';
import 'package:mind_flow/ai/application/ai_note_quality_evaluator.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_mode.dart';
import 'package:mind_flow/ai/application/ai_note_scenario_runner.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';

void main() {
  group('AiScenarioRunMode', () {
    test('uses clear settings labels and analytics values', () {
      expect(
        AiScenarioRunMode.smokeSequential.settingsTitle,
        'Run AI Scenario Smoke Test',
      );
      expect(
        AiScenarioRunMode.actionRecallSmoke.settingsTitle,
        'Run AI Action Recall Smoke Test',
      );
      expect(
        AiScenarioRunMode.actionRecallSmoke.analyticsValue,
        'action_recall_smoke',
      );
      expect(
        AiScenarioRunMode.actionRecallSmoke.repeatCount,
        1,
      );
      expect(
        AiScenarioRunMode.coverageSequential.analyticsValue,
        'coverage_sequential',
      );
      expect(
        AiScenarioRunMode.coverageRepeated.repeatCount,
        2,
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

  group('planAiScenarioSequentialGuard', () {
    test('skips cooldown for quick sequential notes', () {
      final decision = planAiScenarioSequentialGuard(
        processingMs: 8000,
        queueDepth: 1,
        paused: false,
      );

      expect(decision.reason, 'none');
      expect(decision.cooldown, Duration.zero);
      expect(decision.heatGuardTriggered, isFalse);
    });

    test('adds a pressure cooldown for slower sequential notes', () {
      final decision = planAiScenarioSequentialGuard(
        processingMs: 32000,
        queueDepth: 2,
        paused: false,
      );

      expect(decision.reason, 'queue_pressure');
      expect(decision.cooldown, aiScenarioLoadPressureCooldown);
      expect(decision.heatGuardTriggered, isFalse);
    });

    test('triggers heat guard when sequential notes get very hot', () {
      final decision = planAiScenarioSequentialGuard(
        processingMs: 95000,
        queueDepth: 4,
        paused: true,
      );

      expect(decision.reason, 'heat_guard');
      expect(decision.cooldown, aiScenarioLoadHeatCooldown);
      expect(decision.heatGuardTriggered, isTrue);
    });
  });

  group('GPU scenario pacing helpers', () {
    test('uses lower-pressure pacing for Vulkan runs', () {
      expect(
        scenarioLoadWaveSizeForBackend(AiBackendType.llamaVulkan),
        1,
      );
      expect(
        scenarioLoadTargetQueueDepthForBackend(AiBackendType.llamaVulkan),
        0,
      );
      expect(
        scenarioMinimumSequentialCooldownForBackend(
          AiBackendType.llamaVulkan,
        ),
        aiScenarioLoadBaseCooldown,
      );
    });

    test('keeps default pacing for CPU runs', () {
      expect(
        scenarioLoadWaveSizeForBackend(AiBackendType.llamaCpu),
        aiScenarioLoadWaveSize,
      );
      expect(
        scenarioLoadTargetQueueDepthForBackend(AiBackendType.llamaCpu),
        aiScenarioLoadTargetQueueDepth,
      );
      expect(
        scenarioMinimumSequentialCooldownForBackend(AiBackendType.llamaCpu),
        Duration.zero,
      );
    });

    test('demotes GPU only after repeated runtime trouble on long runs', () {
      expect(
        shouldDemoteGpuScenarioRun(
          mode: AiScenarioRunMode.coverageSequential,
          gpuRuntimeTroubleCount: 1,
        ),
        isFalse,
      );
      expect(
        shouldDemoteGpuScenarioRun(
          mode: AiScenarioRunMode.coverageSequential,
          gpuRuntimeTroubleCount: aiScenarioGpuTroubleDemotionThreshold,
        ),
        isTrue,
      );
      expect(
        shouldDemoteGpuScenarioRun(
          mode: AiScenarioRunMode.smokeSequential,
          gpuRuntimeTroubleCount: aiScenarioGpuTroubleDemotionThreshold,
        ),
        isFalse,
      );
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
        attemptIndex: 1,
        repeatCount: 1,
        aiStatus: 'succeeded',
        aiError: null,
        refinedText: 'Buy milk.',
        primaryKind: 'task',
        primaryCategory: 'shopping',
        confidence: 0.9,
        suggestionCount: 1,
        actionableSuggestionCount: 1,
        suggestionKinds: <String>['task'],
        hasLabelSuggestion: false,
        waveNumber: 2,
        backendType: 'llama_vulkan',
        jobStage: null,
        jobError: null,
        processingMs: 1400,
        flowHistory: <String>['created', 'wave_2_enqueued', 'final:succeeded'],
        flags: <String>[],
        noteIntentClass: 'actionable_mixed',
        decisionReason: 'Tiny task stayed actionable after refine.',
        routingSummary: <String, Object?>{
          'preActionKinds': <String>['task'],
          'mergedActionKinds': <String>['task'],
          'refineActionClauseCount': 1,
          'actionExtractOutcome': 'succeeded',
          'compactActionExtractAccepted': true,
          'preservedRefinementUsed': true,
          'effectiveAllowedKinds': <String>['task'],
          'actionExtractSkippedReason': null,
          'validatedActionSuggestionCount': 1,
        },
      );

      expect(result.toLogJson()['waveNumber'], 2);
      expect(result.toLogJson()['attemptIndex'], 1);
      expect(result.toLogJson()['backendType'], 'llama_vulkan');
      expect(
        (result.toLogJson()['evaluation']
            as Map<String, Object?>)['runtimeVerdict'],
        AiScenarioRuntimeVerdict.success.wireValue,
      );
      expect(
        result.toLogJson()['expectedLane'],
        AiGoldenNoteLane.mixedStaged.wireValue,
      );
      expect(
        result.toLogJson()['minimumOutcome'],
        AiGoldenNoteMinimumOutcome.actionableSuggestions.wireValue,
      );
      expect(
        (result.toLogJson()['routingSummary']
            as Map<String, Object?>)['actionExtractOutcome'],
        'succeeded',
      );
      expect(
        (result.toLogJson()['routingSummary']
            as Map<String, Object?>)['compactActionExtractAccepted'],
        isTrue,
      );
      expect(result.toReportJson()['syntheticInput'], 'Buy milk');
      expect(result.toReportJson()['refinedText'], 'Buy milk.');
    });
  });

  group('golden-note certification reporting', () {
    test('uses an explicit report type on exports', () {
      const export = AiScenarioRunExport(
        markdownPath: 'report.md',
        jsonPath: 'report.json',
        reportType: aiGoldenNoteCertificationReportType,
        passed: 8,
        failed: 2,
        scenarioCount: 10,
        mode: 'coverage_sequential',
        repeatCount: 1,
        maxQueueDepthSeen: 1,
        cooldownCount: 0,
        heatGuardCount: 0,
      );

      expect(export.reportType, aiGoldenNoteCertificationReportType);
    });

    test('summarizes backend usage in the report payload', () {
      const scenario = AiNoteScenario(
        id: 'tiny_note',
        language: 'en',
        category: 'task',
        inputText: 'Buy milk',
        expected: <String>['refined_text'],
      );
      const cpuResult = AiScenarioResult(
        scenario: scenario,
        noteId: 1,
        noteRevision: 1,
        attemptIndex: 1,
        repeatCount: 2,
        aiStatus: 'succeeded',
        aiError: null,
        refinedText: 'Buy milk.',
        primaryKind: 'task',
        primaryCategory: 'shopping',
        confidence: 0.9,
        suggestionCount: 2,
        actionableSuggestionCount: 1,
        suggestionKinds: <String>['task', 'label'],
        hasLabelSuggestion: true,
        waveNumber: null,
        backendType: 'llama_cpu',
        jobStage: null,
        jobError: null,
        processingMs: 1200,
        flowHistory: <String>['created', 'final:succeeded'],
        flags: <String>[],
        noteIntentClass: 'actionable_mixed',
        decisionReason: 'Tiny task stayed actionable after refine.',
        routingSummary: <String, Object?>{},
      );
      const unknownResult = AiScenarioResult(
        scenario: scenario,
        noteId: 2,
        noteRevision: 1,
        attemptIndex: 2,
        repeatCount: 2,
        aiStatus: 'failed',
        aiError: 'timeout',
        refinedText: '',
        primaryKind: null,
        primaryCategory: null,
        confidence: null,
        suggestionCount: 0,
        actionableSuggestionCount: 0,
        suggestionKinds: <String>[],
        hasLabelSuggestion: false,
        waveNumber: null,
        backendType: null,
        jobStage: 'refine_only',
        jobError: 'timeout',
        processingMs: 2400,
        flowHistory: <String>['created', 'final:failed'],
        flags: <String>[],
        noteIntentClass: null,
        decisionReason: null,
        routingSummary: <String, Object?>{},
      );

      final payload = buildAiScenarioRunReportPayload(
        runId: 'run-1',
        mode: 'coverage_sequential',
        elapsedMs: 3600,
        results: const <AiScenarioResult>[cpuResult, unknownResult],
        maxQueueDepthSeen: 1,
        cooldownCount: 0,
        heatGuardCount: 0,
        repeatCount: 2,
      );

      expect(payload['reportType'], aiGoldenNoteCertificationReportType);
      expect(payload['backendSummary'], <String, int>{
        'llama_cpu': 1,
        'unknown': 1,
      });
      final repeatSummary = payload['repeatSummary'] as Map<String, Object?>;
      expect(repeatSummary['flakyCaseCount'], 1);
      expect(repeatSummary['stableFailCaseCount'], 0);
    });
  });
}
