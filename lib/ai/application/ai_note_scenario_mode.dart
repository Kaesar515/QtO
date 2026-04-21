enum AiScenarioRunMode {
  smokeSequential,
  coverageSequential,
  loadWaves;

  String get analyticsValue => switch (this) {
        AiScenarioRunMode.smokeSequential => 'smoke_sequential',
        AiScenarioRunMode.coverageSequential => 'coverage_sequential',
        AiScenarioRunMode.loadWaves => 'load_waves',
      };

  String get settingsTitle => switch (this) {
        AiScenarioRunMode.smokeSequential => 'Run AI Scenario Smoke Test',
        AiScenarioRunMode.coverageSequential => 'Run AI Scenario Coverage Test',
        AiScenarioRunMode.loadWaves => 'Run AI Scenario Load Test',
      };

  String get settingsSubtitle => switch (this) {
        AiScenarioRunMode.smokeSequential =>
          'Seed a small mixed set, process it sequentially, and export a report',
        AiScenarioRunMode.coverageSequential =>
          'Process the full synthetic coverage set sequentially for correctness',
        AiScenarioRunMode.loadWaves =>
          'Queue multiple synthetic notes in paced waves to test load without cooking the device',
      };

  String get pendingMessage => switch (this) {
        AiScenarioRunMode.smokeSequential =>
          'Running AI scenario smoke test...',
        AiScenarioRunMode.coverageSequential =>
          'Running AI scenario coverage test sequentially...',
        AiScenarioRunMode.loadWaves =>
          'Running AI scenario load test in paced waves...',
      };

  bool get isLoad => this == AiScenarioRunMode.loadWaves;
}

const int aiScenarioLoadQueueCap = 6;
const int aiScenarioLoadWaveSize = 4;
const int aiScenarioLoadTargetQueueDepth = 1;
const Duration aiScenarioLoadPollingInterval = Duration(milliseconds: 500);
const Duration aiScenarioLoadDrainTimeout = Duration(minutes: 3);
const Duration aiScenarioLoadBaseCooldown = Duration(milliseconds: 1200);
const Duration aiScenarioLoadPressureCooldown = Duration(seconds: 3);
const Duration aiScenarioLoadHeatCooldown = Duration(seconds: 7);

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
