import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

void main() {
  test('thermal top messages respect warm/hot preference but not critical', () {
    const warm = AiCoolingStatus(
      kind: AiCoolingStatusKind.warm,
      message: 'warm',
    );
    const hot = AiCoolingStatus(
      kind: AiCoolingStatusKind.hot,
      message: 'hot',
    );
    const critical = AiCoolingStatus(
      kind: AiCoolingStatusKind.critical,
      message: 'critical',
    );

    const queuedNotes = AiNoteQueueStatus(
      queuedCount: 1,
      activeCount: 0,
      maxQueuedCount: 0,
      queuedNoteIds: <int>[1],
    );

    expect(
      shouldShowThermalTopMessage(
        null,
        warm,
        messagesEnabled: true,
        queueStatus: queuedNotes,
      ),
      isTrue,
    );
    expect(
      shouldShowThermalTopMessage(
        null,
        warm,
        messagesEnabled: false,
        queueStatus: queuedNotes,
      ),
      isFalse,
    );
    expect(
      shouldShowThermalTopMessage(
        warm,
        hot,
        messagesEnabled: true,
        queueStatus: queuedNotes,
      ),
      isTrue,
    );
    expect(
      shouldShowThermalTopMessage(
        hot,
        hot,
        messagesEnabled: true,
        queueStatus: queuedNotes,
      ),
      isFalse,
    );
    expect(
      shouldShowThermalTopMessage(
        hot,
        critical,
        messagesEnabled: false,
      ),
      isTrue,
    );
  });

  test('thermal top popup decisions expose disabled, duplicate, and no-overlay skips',
      () {
    const warm = AiCoolingStatus(
      kind: AiCoolingStatusKind.warm,
      message: 'warm',
    );
    const hot = AiCoolingStatus(
      kind: AiCoolingStatusKind.hot,
      message: 'hot',
    );
    const queuedNotes = AiNoteQueueStatus(
      queuedCount: 1,
      activeCount: 0,
      maxQueuedCount: 0,
      queuedNoteIds: <int>[1],
    );

    expect(
      evaluateThermalTopMessageAttempt(
        null,
        warm,
        messagesEnabled: true,
        hasOverlay: true,
        queueStatus: queuedNotes,
      ),
      ThermalTopMessageAttemptResult.shown,
    );
    expect(
      evaluateThermalTopMessageAttempt(
        null,
        warm,
        messagesEnabled: false,
        hasOverlay: true,
        queueStatus: queuedNotes,
      ),
      ThermalTopMessageAttemptResult.skippedDisabled,
    );
    expect(
      evaluateThermalTopMessageAttempt(
        hot,
        hot,
        messagesEnabled: true,
        hasOverlay: true,
        queueStatus: queuedNotes,
      ),
      ThermalTopMessageAttemptResult.skippedDuplicate,
    );
    expect(
      evaluateThermalTopMessageAttempt(
        warm,
        hot,
        messagesEnabled: true,
        hasOverlay: false,
        queueStatus: queuedNotes,
      ),
      ThermalTopMessageAttemptResult.skippedNoOverlay,
    );
  });

  test('thermal top popup duration is longer for warm, hot, and critical states',
      () {
    expect(
      thermalTopMessageDuration(AiCoolingStatusKind.none),
      const Duration(milliseconds: 2600),
    );
    expect(
      thermalTopMessageDuration(AiCoolingStatusKind.warm),
      const Duration(seconds: 5),
    );
    expect(
      thermalTopMessageDuration(AiCoolingStatusKind.hot),
      const Duration(seconds: 8),
    );
    expect(
      thermalTopMessageDuration(AiCoolingStatusKind.critical),
      const Duration(seconds: 10),
    );
  });

  test('thermal top popup decisions suppress idle and benchmark-only thermal observation',
      () {
    const warm = AiCoolingStatus(
      kind: AiCoolingStatusKind.warm,
      message: 'warm',
    );
    const hot = AiCoolingStatus(
      kind: AiCoolingStatusKind.hot,
      message: 'hot',
    );
    const idleQueue = AiNoteQueueStatus(
      queuedCount: 0,
      activeCount: 0,
      maxQueuedCount: 0,
    );
    const benchmarkWork = AiWorkSchedulerStatus(
      parallelSupported: false,
      activeWorkTypes: <AiWorkType>[AiWorkType.benchmark],
      pendingInteractive: 0,
      pendingBackground: 0,
      pendingMaintenance: 0,
      backgroundPausedForInteractive: false,
      backgroundManuallyPaused: false,
    );

    expect(
      evaluateThermalTopMessageAttempt(
        null,
        warm,
        messagesEnabled: true,
        hasOverlay: true,
        queueStatus: idleQueue,
      ),
      ThermalTopMessageAttemptResult.skippedNoAffectedWork,
    );
    expect(
      evaluateThermalTopMessageAttempt(
        null,
        hot,
        messagesEnabled: true,
        hasOverlay: true,
        queueStatus: idleQueue,
        workStatus: benchmarkWork,
      ),
      ThermalTopMessageAttemptResult.skippedNoAffectedWork,
    );
  });

  test('thermal top popup decisions still show when queued or interactive AI work is affected',
      () {
    const warm = AiCoolingStatus(
      kind: AiCoolingStatusKind.warm,
      message: 'warm',
    );
    const queuedNotes = AiNoteQueueStatus(
      queuedCount: 2,
      activeCount: 0,
      maxQueuedCount: 0,
      queuedNoteIds: <int>[1, 2],
    );
    const chatWork = AiWorkSchedulerStatus(
      parallelSupported: false,
      activeWorkTypes: <AiWorkType>[AiWorkType.chatInteractive],
      pendingInteractive: 0,
      pendingBackground: 0,
      pendingMaintenance: 0,
      backgroundPausedForInteractive: false,
      backgroundManuallyPaused: false,
    );

    expect(
      evaluateThermalTopMessageAttempt(
        null,
        warm,
        messagesEnabled: true,
        hasOverlay: true,
        queueStatus: queuedNotes,
      ),
      ThermalTopMessageAttemptResult.shown,
    );
    expect(
      evaluateThermalTopMessageAttempt(
        null,
        warm,
        messagesEnabled: true,
        hasOverlay: true,
        workStatus: chatWork,
      ),
      ThermalTopMessageAttemptResult.shown,
    );
  });

  test('cooling status provider refreshes live timer text while a hot break is active',
      () async {
    final blockedUntil = DateTime.now().add(const Duration(seconds: 3));
    final container = ProviderContainer(
      overrides: [
        aiNoteQueueStatusProvider.overrideWith(
          (ref) => Stream.value(
            const AiNoteQueueStatus(
              queuedCount: 1,
              activeCount: 0,
              maxQueuedCount: 6,
            ),
          ),
        ),
        aiThermalGuardStateProvider.overrideWith(
          (ref) => Stream.value(
            AiThermalGuardState(
              snapshot: const DeviceThermalSnapshot(
                level: DeviceThermalLevel.hot,
                batteryTempC: 42.0,
                source: 'android',
                supportsNativeThermal: true,
                thermalStatusName: 'severe',
              ),
              cooldownLevel: DeviceThermalLevel.hot,
              blockedUntil: blockedUntil,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final subscription = container.listen<AiCoolingStatus>(
      aiCoolingStatusProvider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    final first = container.read(aiCoolingStatusProvider);
    await Future<void>.delayed(const Duration(seconds: 1, milliseconds: 100));
    final second = container.read(aiCoolingStatusProvider);

    expect(first.kind, AiCoolingStatusKind.hot);
    expect(first.timerLabel, isNotNull);
    expect(second.timerLabel, isNotNull);
    expect(second.timerLabel, isNot(first.timerLabel));
  });
}
