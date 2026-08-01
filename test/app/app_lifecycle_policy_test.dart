import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_background_drain_session.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/app/app_lifecycle_policy.dart';
import 'package:mind_flow/platform/background_ai_service_bridge.dart';

void main() {
  test(
      'background drain ignores inactive and enters only once on paused/hidden',
      () {
    expect(
      shouldEnterBackgroundDrainForLifecycle(
        AppLifecycleState.inactive,
        alreadyEntered: false,
        aiWorkAllowed: true,
      ),
      isFalse,
    );
    expect(
      shouldEnterBackgroundDrainForLifecycle(
        AppLifecycleState.paused,
        alreadyEntered: false,
        aiWorkAllowed: true,
      ),
      isTrue,
    );
    expect(
      shouldEnterBackgroundDrainForLifecycle(
        AppLifecycleState.hidden,
        alreadyEntered: true,
        aiWorkAllowed: true,
      ),
      isFalse,
    );
    expect(
      shouldEnterBackgroundDrainForLifecycle(
        AppLifecycleState.paused,
        alreadyEntered: false,
        aiWorkAllowed: false,
      ),
      isFalse,
    );
    expect(
      shouldResetBackgroundDrainForLifecycle(AppLifecycleState.resumed),
      isTrue,
    );
  });

  test('hidden drain with queued or active note work requests a service start',
      () {
    final request = resolveBackgroundAiServiceRequest(
      backgroundDrainEntered: true,
      session: AiBackgroundDrainSession(
        reason: 'app_hidden',
        maxTotalNotes: 3,
        activeCountedInBudget: true,
        remainingAdditionalStarts: 2,
        startedAt: DateTime(2026, 5, 14, 17),
        maxDuration: const Duration(seconds: 75),
      ),
      queueStatus: const AiNoteQueueStatus(
        queuedCount: 1,
        activeCount: 1,
        activeNoteId: 42,
        maxQueuedCount: 0,
      ),
    );

    expect(request, isNotNull);
    expect(request!.activeNoteId, 42);
    expect(request.maxTotalNotes, 3);
    expect(
      request.deadlineEpochMillis,
      DateTime(2026, 5, 14, 17)
          .add(const Duration(seconds: 75))
          .millisecondsSinceEpoch,
    );
  });

  test('initial service request can be built before hidden drain begins', () {
    final now = DateTime(2026, 7, 31, 12);
    final request = buildInitialBackgroundAiServiceRequest(
      reason: 'app_paused',
      queueStatus: const AiNoteQueueStatus(
        queuedCount: 2,
        activeCount: 1,
        activeNoteId: 9,
        maxQueuedCount: 2,
      ),
      now: now,
    );

    expect(request, isNotNull);
    expect(request!.remainingAdditionalStarts, 2);
    expect(
      request.deadlineEpochMillis,
      now.add(const Duration(seconds: 75)).millisecondsSinceEpoch,
    );
  });

  test('notification stops once hidden drain no longer has runnable work', () {
    final stoppedByResume = resolveBackgroundAiServiceRequest(
      backgroundDrainEntered: false,
      session: AiBackgroundDrainSession(
        reason: 'app_hidden',
        maxTotalNotes: 3,
        activeCountedInBudget: true,
        remainingAdditionalStarts: 1,
        startedAt: DateTime(2026, 5, 14, 17),
        maxDuration: const Duration(seconds: 75),
      ),
      queueStatus: const AiNoteQueueStatus(
        queuedCount: 1,
        activeCount: 0,
        maxQueuedCount: 0,
      ),
    );
    final stoppedByDrainEnd = resolveBackgroundAiServiceRequest(
      backgroundDrainEntered: true,
      session: AiBackgroundDrainSession(
        reason: 'app_hidden',
        maxTotalNotes: 3,
        activeCountedInBudget: true,
        remainingAdditionalStarts: 1,
        startedAt: DateTime(2026, 5, 14, 17),
        maxDuration: const Duration(seconds: 75),
        stopReason: 'time_budget_elapsed',
      ),
      queueStatus: const AiNoteQueueStatus(
        queuedCount: 1,
        activeCount: 0,
        maxQueuedCount: 0,
      ),
    );

    expect(stoppedByResume, isNull);
    expect(stoppedByDrainEnd, isNull);
  });
}
