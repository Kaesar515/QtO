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
  });

  final AiRuntimeResidency residency;
  final bool backgroundQueuePaused;
  final String? backgroundPauseReason;
}

enum AiRuntimeControlAction {
  none,
  load,
  unload,
  pauseQueue,
  resumeQueue,
}

class AiRuntimeControlPresentation {
  const AiRuntimeControlPresentation({
    required this.statusLabel,
    required this.action,
    this.actionLabel,
    this.reason,
  });

  final String statusLabel;
  final AiRuntimeControlAction action;
  final String? actionLabel;
  final String? reason;

  bool get hasAction => action != AiRuntimeControlAction.none && actionLabel != null;
}

AiRuntimeControlPresentation deriveAiRuntimeControlPresentation({
  required AiRuntimeControlStatus controlStatus,
  required AiCoolingStatus coolingStatus,
  AiNoteQueueStatus? queueStatus,
  AiWorkSchedulerStatus? workStatus,
}) {
  final activeTypes = workStatus?.activeWorkTypes ?? const <AiWorkType>[];
  final hasActiveBackground = activeTypes.contains(AiWorkType.noteRefine) ||
      activeTypes.contains(AiWorkType.noteRetry);
  final hasBusyInteractive = activeTypes.contains(AiWorkType.chatInteractive);
  final hasBusyMaintenance = activeTypes.contains(AiWorkType.benchmark) ||
      activeTypes.contains(AiWorkType.warmup);
  final hasQueuedBackground = (queueStatus?.queuedCount ?? 0) > 0;
  final hasHotCooldown =
      coolingStatus.kind == AiCoolingStatusKind.hot ||
      coolingStatus.kind == AiCoolingStatusKind.critical;

  if (hasHotCooldown) {
    return AiRuntimeControlPresentation(
      statusLabel: coolingStatus.label ?? 'Cooling down',
      action: AiRuntimeControlAction.none,
      reason: coolingStatus.message,
    );
  }

  if (controlStatus.residency == AiRuntimeResidency.loading) {
    return const AiRuntimeControlPresentation(
      statusLabel: 'Loading AI',
      action: AiRuntimeControlAction.none,
    );
  }

  if (controlStatus.residency == AiRuntimeResidency.unloading) {
    return const AiRuntimeControlPresentation(
      statusLabel: 'Unloading AI',
      action: AiRuntimeControlAction.none,
    );
  }

  if (controlStatus.backgroundQueuePaused) {
    return AiRuntimeControlPresentation(
      statusLabel: 'Queue paused',
      action: AiRuntimeControlAction.resumeQueue,
      actionLabel: 'Resume queue',
      reason: controlStatus.backgroundPauseReason,
    );
  }

  if (hasBusyInteractive || hasBusyMaintenance) {
    return const AiRuntimeControlPresentation(
      statusLabel: 'AI busy',
      action: AiRuntimeControlAction.none,
    );
  }

  if (hasActiveBackground) {
    return const AiRuntimeControlPresentation(
      statusLabel: 'AI loaded',
      action: AiRuntimeControlAction.pauseQueue,
      actionLabel: 'Pause after current',
    );
  }

  if (hasQueuedBackground) {
    return const AiRuntimeControlPresentation(
      statusLabel: 'AI loaded',
      action: AiRuntimeControlAction.pauseQueue,
      actionLabel: 'Pause queue',
    );
  }

  if (controlStatus.residency == AiRuntimeResidency.loaded) {
    return const AiRuntimeControlPresentation(
      statusLabel: 'AI loaded',
      action: AiRuntimeControlAction.unload,
      actionLabel: 'Unload AI',
    );
  }

  return const AiRuntimeControlPresentation(
    statusLabel: 'AI unloaded',
    action: AiRuntimeControlAction.load,
    actionLabel: 'Load AI',
  );
}
