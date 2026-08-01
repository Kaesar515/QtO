import 'package:mind_flow/ai/application/ai_background_drain_session.dart';

class AiBackgroundDrainPolicyDecision {
  const AiBackgroundDrainPolicyDecision({
    required this.allowNextHiddenStart,
    required this.reason,
    this.releaseRuntime = false,
    this.stopReason,
  });

  final bool allowNextHiddenStart;
  final String reason;
  final bool releaseRuntime;
  final String? stopReason;
}

class AiBackgroundDrainPolicy {
  const AiBackgroundDrainPolicy();

  AiBackgroundDrainPolicyDecision evaluate({
    required AiBackgroundDrainSession session,
    required bool hasQueuedNotes,
    required bool manualRuntimeBlocked,
    required bool cooldownActive,
    required String? cooldownReason,
    DateTime? now,
  }) {
    if (!hasQueuedNotes) {
      return const AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: false,
        reason: 'Background drain queue is empty.',
        releaseRuntime: true,
        stopReason: 'queue_empty',
      );
    }
    final explicitStopReason = session.stopReason;
    if (explicitStopReason != null) {
      return AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: false,
        reason: switch (explicitStopReason) {
          'memory_pressure' =>
            'Background drain stopped after memory pressure.',
          'time_budget_elapsed' => 'Background drain time budget elapsed.',
          _ =>
            'Background AI stopped because Android could not keep it safely running.',
        },
        releaseRuntime: true,
        stopReason: explicitStopReason,
      );
    }
    if (session.remainingAdditionalStarts <= 0) {
      return const AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: false,
        reason: 'Background drain budget is exhausted.',
        releaseRuntime: true,
        stopReason: 'budget_exhausted',
      );
    }
    if (session.memoryPressureSeen) {
      return const AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: false,
        reason: 'Background drain stopped after memory pressure.',
        releaseRuntime: true,
        stopReason: 'memory_pressure',
      );
    }
    if ((now ?? DateTime.now()).difference(session.startedAt) >=
        session.maxDuration) {
      return const AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: false,
        reason: 'Background drain time budget elapsed.',
        releaseRuntime: true,
        stopReason: 'time_budget_elapsed',
      );
    }
    if (manualRuntimeBlocked) {
      return const AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: false,
        reason: 'Background drain paused for a manual runtime action.',
        releaseRuntime: true,
        stopReason: 'manual_stop',
      );
    }
    if (cooldownActive) {
      final reason = cooldownReason?.trim();
      return AiBackgroundDrainPolicyDecision(
        allowNextHiddenStart: false,
        reason: reason == null || reason.isEmpty
            ? 'Background drain is waiting for runtime cooldown.'
            : reason,
        releaseRuntime: false,
        stopReason: reason != null && reason.toLowerCase().contains('thermal')
            ? 'thermal_pause'
            : null,
      );
    }
    return const AiBackgroundDrainPolicyDecision(
      allowNextHiddenStart: true,
      reason: 'Background drain can continue.',
    );
  }
}
