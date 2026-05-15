import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';

enum AiRuntimeResidency {
  unloaded,
  loading,
  loaded,
  unloading,
}

class AiRuntimeControlStatus {
  const AiRuntimeControlStatus({
    required this.residency,
    required this.backgroundQueuePaused,
    this.backgroundPauseReason,
    this.runtimeResting = false,
    this.runtimeRestReason,
    this.runtimeRestUntil,
  });

  final AiRuntimeResidency residency;
  final bool backgroundQueuePaused;
  final String? backgroundPauseReason;
  final bool runtimeResting;
  final String? runtimeRestReason;
  final DateTime? runtimeRestUntil;
}

enum AiRuntimeControlAction {
  none,
  load,
  unload,
  pauseQueue,
  resumeQueue,
}

enum AiRuntimeControlStatusKind {
  cooling,
  resting,
  loading,
  unloading,
  loaded,
  unloaded,
}

class AiRuntimeControlPresentation {
  const AiRuntimeControlPresentation({
    required this.statusKind,
    required this.statusLabel,
    required this.action,
    this.actionLabel,
    this.reason,
  });

  final AiRuntimeControlStatusKind statusKind;
  final String statusLabel;
  final AiRuntimeControlAction action;
  final String? actionLabel;
  final String? reason;

  bool get hasAction => action != AiRuntimeControlAction.none && actionLabel != null;
}

bool aiRuntimeHasActiveNoteWork({
  AiNoteQueueStatus? queueStatus,
  AiWorkSchedulerStatus? workStatus,
}) {
  if ((queueStatus?.activeCount ?? 0) > 0) {
    return true;
  }
  final activeTypes = workStatus?.activeWorkTypes ?? const <AiWorkType>[];
  return activeTypes.contains(AiWorkType.noteRefine) ||
      activeTypes.contains(AiWorkType.noteRetry);
}

AiRuntimeControlPresentation deriveAiRuntimeControlPresentation({
  required AiRuntimeControlStatus controlStatus,
  required AiCoolingStatus coolingStatus,
  AiNoteQueueStatus? queueStatus,
  AiWorkSchedulerStatus? workStatus,
}) {
  final activeTypes = workStatus?.activeWorkTypes ?? const <AiWorkType>[];
  final hasBusyInteractive = activeTypes.contains(AiWorkType.chatInteractive);
  final hasBusyMaintenance = activeTypes.contains(AiWorkType.benchmark) ||
      activeTypes.contains(AiWorkType.warmup);
  final hasBusyNote = aiRuntimeHasActiveNoteWork(
    queueStatus: queueStatus,
    workStatus: workStatus,
  );
  final hasHotCooldown =
      coolingStatus.kind == AiCoolingStatusKind.hot ||
      coolingStatus.kind == AiCoolingStatusKind.critical;

  if (hasHotCooldown) {
    return AiRuntimeControlPresentation(
      statusKind: AiRuntimeControlStatusKind.cooling,
      statusLabel: coolingStatus.label ?? 'Cooling down',
      action: controlStatus.residency == AiRuntimeResidency.loaded
          ? AiRuntimeControlAction.unload
          : AiRuntimeControlAction.none,
      actionLabel: controlStatus.residency == AiRuntimeResidency.loaded
          ? 'Unload AI'
          : null,
      reason: coolingStatus.message,
    );
  }

  if (controlStatus.runtimeResting) {
    return AiRuntimeControlPresentation(
      statusKind: AiRuntimeControlStatusKind.resting,
      statusLabel: 'AI resting',
      action: AiRuntimeControlAction.none,
      reason: controlStatus.runtimeRestReason,
    );
  }

  if (controlStatus.residency == AiRuntimeResidency.loading) {
    return const AiRuntimeControlPresentation(
      statusKind: AiRuntimeControlStatusKind.loading,
      statusLabel: 'Loading AI',
      action: AiRuntimeControlAction.none,
    );
  }

  if (controlStatus.residency == AiRuntimeResidency.unloading) {
    return const AiRuntimeControlPresentation(
      statusKind: AiRuntimeControlStatusKind.unloading,
      statusLabel: 'Unloading AI',
      action: AiRuntimeControlAction.none,
    );
  }

  if (controlStatus.residency == AiRuntimeResidency.loaded) {
    final statusLabel = hasBusyInteractive || hasBusyMaintenance || hasBusyNote
        ? 'AI busy'
        : controlStatus.backgroundQueuePaused
            ? 'AI paused'
            : 'AI loaded';
    return AiRuntimeControlPresentation(
      statusKind: AiRuntimeControlStatusKind.loaded,
      statusLabel: statusLabel,
      action: AiRuntimeControlAction.unload,
      actionLabel: 'Unload AI',
      reason: controlStatus.backgroundPauseReason,
    );
  }

  if (hasBusyNote) {
    return const AiRuntimeControlPresentation(
      statusKind: AiRuntimeControlStatusKind.loaded,
      statusLabel: 'AI busy',
      action: AiRuntimeControlAction.none,
    );
  }

  return const AiRuntimeControlPresentation(
    statusKind: AiRuntimeControlStatusKind.unloaded,
    statusLabel: 'AI unloaded',
    action: AiRuntimeControlAction.load,
    actionLabel: 'Load AI',
  );
}
