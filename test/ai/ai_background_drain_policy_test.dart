import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_background_drain_policy.dart';
import 'package:mind_flow/ai/application/ai_background_drain_session.dart';

void main() {
  const policy = AiBackgroundDrainPolicy();
  final now = DateTime(2026, 5, 14, 12);

  AiBackgroundDrainSession buildSession({
    int remainingAdditionalStarts = 2,
    bool memoryPressureSeen = false,
    DateTime? startedAt,
  }) {
    return AiBackgroundDrainSession(
      reason: 'app_hidden',
      maxTotalNotes: 3,
      activeCountedInBudget: true,
      remainingAdditionalStarts: remainingAdditionalStarts,
      startedAt: startedAt ?? now,
      maxDuration: const Duration(seconds: 75),
      memoryPressureSeen: memoryPressureSeen,
    );
  }

  test('blocks next hidden start when the remaining budget is exhausted', () {
    final decision = policy.evaluate(
      session: buildSession(remainingAdditionalStarts: 0),
      hasQueuedNotes: true,
      manualRuntimeBlocked: false,
      cooldownActive: false,
      cooldownReason: null,
      now: now,
    );

    expect(decision.allowNextHiddenStart, isFalse);
    expect(decision.reason, 'Background drain budget is exhausted.');
    expect(decision.releaseRuntime, isTrue);
    expect(decision.stopReason, 'budget_exhausted');
  });

  test('blocks next hidden start after memory pressure in the same drain window',
      () {
    final decision = policy.evaluate(
      session: buildSession(memoryPressureSeen: true),
      hasQueuedNotes: true,
      manualRuntimeBlocked: false,
      cooldownActive: false,
      cooldownReason: null,
      now: now,
    );

    expect(decision.allowNextHiddenStart, isFalse);
    expect(decision.reason, 'Background drain stopped after memory pressure.');
    expect(decision.releaseRuntime, isTrue);
    expect(decision.stopReason, 'memory_pressure');
  });

  test('blocks next hidden start when the drain duration expires', () {
    final decision = policy.evaluate(
      session: buildSession(startedAt: now.subtract(const Duration(seconds: 90))),
      hasQueuedNotes: true,
      manualRuntimeBlocked: false,
      cooldownActive: false,
      cooldownReason: null,
      now: now,
    );

    expect(decision.allowNextHiddenStart, isFalse);
    expect(decision.reason, 'Background drain time budget elapsed.');
    expect(decision.releaseRuntime, isTrue);
    expect(decision.stopReason, 'time_budget_elapsed');
  });

  test('blocks next hidden start during cooldown without ending the drain window',
      () {
    final decision = policy.evaluate(
      session: buildSession(),
      hasQueuedNotes: true,
      manualRuntimeBlocked: false,
      cooldownActive: true,
      cooldownReason: 'Thermal cooldown is active.',
      now: now,
    );

    expect(decision.allowNextHiddenStart, isFalse);
    expect(decision.reason, 'Thermal cooldown is active.');
    expect(decision.releaseRuntime, isFalse);
    expect(decision.stopReason, 'thermal_pause');
  });
}
