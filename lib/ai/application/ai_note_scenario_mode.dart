import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';

enum AiScenarioRunMode {
  actionRecallSmoke,
  smokeSequential,
  coverageSequential,
  coverageRepeated,
  loadWaves;

  String get analyticsValue => switch (this) {
        AiScenarioRunMode.actionRecallSmoke => 'action_recall_smoke',
        AiScenarioRunMode.smokeSequential => 'smoke_sequential',
        AiScenarioRunMode.coverageSequential => 'coverage_sequential',
        AiScenarioRunMode.coverageRepeated => 'coverage_repeated_x2',
        AiScenarioRunMode.loadWaves => 'load_waves',
      };

  String get settingsTitle => switch (this) {
        AiScenarioRunMode.actionRecallSmoke =>
          'Run AI Action Recall Smoke Test',
        AiScenarioRunMode.smokeSequential => 'Run AI Scenario Smoke Test',
        AiScenarioRunMode.coverageSequential => 'Run AI Scenario Coverage Test',
        AiScenarioRunMode.coverageRepeated =>
          'Run AI Scenario Coverage x2 Test',
        AiScenarioRunMode.loadWaves => 'Run AI Scenario Load Test',
      };

  String get settingsSubtitle => switch (this) {
        AiScenarioRunMode.actionRecallSmoke =>
          'Run a short high-signal set for task and event recall before full coverage',
        AiScenarioRunMode.smokeSequential =>
          'Seed a small mixed set, process it sequentially, and export a report',
        AiScenarioRunMode.coverageSequential =>
          'Process the full synthetic coverage set sequentially for correctness',
        AiScenarioRunMode.coverageRepeated =>
          'Run every synthetic coverage case twice to catch flaky output',
        AiScenarioRunMode.loadWaves =>
          'Queue multiple synthetic notes in paced waves to test load without cooking the device',
      };

  String get pendingMessage => switch (this) {
        AiScenarioRunMode.actionRecallSmoke =>
          'Running AI action recall smoke test...',
        AiScenarioRunMode.smokeSequential =>
          'Running AI scenario smoke test...',
        AiScenarioRunMode.coverageSequential =>
          'Running AI scenario coverage test sequentially...',
        AiScenarioRunMode.coverageRepeated =>
          'Running AI scenario coverage x2 test...',
        AiScenarioRunMode.loadWaves =>
          'Running AI scenario load test in paced waves...',
      };

  bool get isLoad => this == AiScenarioRunMode.loadWaves;

  bool get isCoverage =>
      this == AiScenarioRunMode.coverageSequential ||
      this == AiScenarioRunMode.coverageRepeated;

  int get repeatCount => switch (this) {
        AiScenarioRunMode.coverageRepeated => 2,
        _ => 1,
      };
}

const int aiScenarioLoadQueueCap = 6;
const int aiScenarioLoadWaveSize = 4;
const int aiScenarioLoadTargetQueueDepth = 1;
const Duration aiScenarioLoadQueueRegistrationDelay =
    Duration(milliseconds: 250);
const Duration aiScenarioLoadPollingInterval = Duration(milliseconds: 500);
const Duration aiScenarioLoadDrainTimeout = Duration(minutes: 3);
const Duration aiScenarioLoadBaseCooldown = Duration(milliseconds: 1200);
const Duration aiScenarioLoadPressureCooldown = Duration(seconds: 3);
const Duration aiScenarioLoadHeatCooldown = Duration(seconds: 7);
const int aiScenarioGpuTroubleDemotionThreshold = 2;

class AiScenarioLoadGuardDecision {
  const AiScenarioLoadGuardDecision({
    required this.cooldown,
    required this.heatGuardTriggered,
    required this.reason,
  });

  final Duration cooldown;
  final bool heatGuardTriggered;
  final String reason;
}

AiScenarioLoadGuardDecision planAiScenarioLoadGuard({
  required int drainMs,
  required int maxQueueDepthSeen,
  required int maxActiveElapsedMs,
}) {
  if (drainMs >= 90000 ||
      maxActiveElapsedMs >= 90000 ||
      maxQueueDepthSeen >= aiScenarioLoadQueueCap) {
    return const AiScenarioLoadGuardDecision(
      cooldown: aiScenarioLoadHeatCooldown,
      heatGuardTriggered: true,
      reason: 'heat_guard',
    );
  }

  if (drainMs >= 30000 ||
      maxActiveElapsedMs >= 45000 ||
      maxQueueDepthSeen >= 3) {
    return const AiScenarioLoadGuardDecision(
      cooldown: aiScenarioLoadPressureCooldown,
      heatGuardTriggered: false,
      reason: 'queue_pressure',
    );
  }

  return const AiScenarioLoadGuardDecision(
    cooldown: aiScenarioLoadBaseCooldown,
    heatGuardTriggered: false,
    reason: 'normal_pacing',
  );
}

AiScenarioLoadGuardDecision planAiScenarioSequentialGuard({
  required int processingMs,
  required int queueDepth,
  required bool paused,
}) {
  if (paused || processingMs >= 90000 || queueDepth >= 4) {
    return const AiScenarioLoadGuardDecision(
      cooldown: aiScenarioLoadHeatCooldown,
      heatGuardTriggered: true,
      reason: 'heat_guard',
    );
  }

  if (processingMs >= 30000 || queueDepth >= 2) {
    return const AiScenarioLoadGuardDecision(
      cooldown: aiScenarioLoadPressureCooldown,
      heatGuardTriggered: false,
      reason: 'queue_pressure',
    );
  }

  return const AiScenarioLoadGuardDecision(
    cooldown: Duration.zero,
    heatGuardTriggered: false,
    reason: 'none',
  );
}

int scenarioLoadWaveSizeForBackend(AiBackendType? backendType) {
  if (backendType == AiBackendType.llamaVulkan) {
    return 1;
  }
  return aiScenarioLoadWaveSize;
}

int scenarioLoadTargetQueueDepthForBackend(AiBackendType? backendType) {
  if (backendType == AiBackendType.llamaVulkan) {
    return 0;
  }
  return aiScenarioLoadTargetQueueDepth;
}

Duration scenarioMinimumSequentialCooldownForBackend(
  AiBackendType? backendType,
) {
  if (backendType == AiBackendType.llamaVulkan) {
    return aiScenarioLoadBaseCooldown;
  }
  return Duration.zero;
}

bool shouldDemoteGpuScenarioRun({
  required AiScenarioRunMode mode,
  required int gpuRuntimeTroubleCount,
}) {
  if (gpuRuntimeTroubleCount < aiScenarioGpuTroubleDemotionThreshold) {
    return false;
  }
  return mode.isCoverage || mode.isLoad;
}
