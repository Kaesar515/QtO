import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/database/app_database.dart';

String? aiNoteBackendLabel({
  required String? activeModelId,
  required String? selectedBackendValue,
  bool androidVulkanBf16ShadersEnabled = true,
}) {
  final value = selectedBackendValue?.trim();
  if (value == null || value.isEmpty) {
    return null;
  }
  final selectedBackend = AiBackendType.tryFromValue(value);
  if (selectedBackend == null) {
    return null;
  }
  return backgroundNoteBackendForSelection(
    modelId: activeModelId ?? '',
    selectedBackend: selectedBackend,
    androidVulkanBf16ShadersEnabled: androidVulkanBf16ShadersEnabled,
  ).label;
}

String? aiNoteFlowLabelForNote({
  required Note note,
  required AiNoteQueueStatus? queueStatus,
  required AiThermalGuardState? thermalState,
  required String? noteBackendLabel,
}) {
  return aiNoteFlowLabel(
    noteId: note.id,
    aiStatus: note.aiStatus,
    queueStatus: queueStatus,
    thermalState: thermalState,
    noteBackendLabel: noteBackendLabel,
  );
}

String? aiNoteFlowLabel({
  required int noteId,
  required String aiStatus,
  required AiNoteQueueStatus? queueStatus,
  required AiThermalGuardState? thermalState,
  required String? noteBackendLabel,
}) {
  final coolingStatus = buildAiCoolingStatus(
    thermalState: thermalState,
    queueStatus: queueStatus,
  );
  final activeNoteId = queueStatus?.activeNoteId;
  final queuedIds = queueStatus?.queuedNoteIds ?? const <int>[];
  return aiNoteFlowLabelForState(
    aiStatus: aiStatus,
    isActive: activeNoteId == noteId,
    isQueued: queuedIds.contains(noteId),
    activeStage: queueStatus?.activeStage,
    coolingStatus: coolingStatus,
  );
}

String? aiNoteFlowLabelForState({
  required String aiStatus,
  required bool isActive,
  required bool isQueued,
  required String? activeStage,
  required AiCoolingStatus coolingStatus,
}) {
  if (isActive) {
    final coolingLabel = aiNoteCoolingLabel(coolingStatus);
    if (coolingLabel != null) {
      return coolingLabel;
    }
    return aiNoteStageLabel(activeStage, fallbackStatus: aiStatus);
  }

  if (isQueued) {
    final coolingLabel = aiNoteCoolingLabel(coolingStatus);
    if (coolingLabel != null) {
      return coolingLabel;
    }
    return 'Queued';
  }

  if (aiStatus == AiNoteStatus.queued ||
      aiStatus == AiNoteStatus.processing ||
      aiStatus == AiNoteStatus.retrying ||
      aiStatus == AiNoteStatus.failed) {
    return aiNoteStageLabel(null, fallbackStatus: aiStatus);
  }

  return null;
}

String? aiNoteCoolingLabel(AiCoolingStatus coolingStatus) {
  return switch (coolingStatus.kind) {
    AiCoolingStatusKind.none => null,
    AiCoolingStatusKind.quickBreak => 'Quick cool-down break',
    AiCoolingStatusKind.warm => 'Safer AI mode',
    AiCoolingStatusKind.hot => 'Cooling down',
    AiCoolingStatusKind.critical => 'Cooling down',
  };
}

String aiNoteStageLabel(String? stage, {required String fallbackStatus}) {
  final normalizedStage = stage?.trim().toLowerCase();
  if (normalizedStage != null && normalizedStage.isNotEmpty) {
    return switch (normalizedStage) {
      'queued' => 'Queued',
      'processing' => 'Preparing',
      'refine_only' => 'Refining',
      'refine_only_note' => 'Refining',
      'persisting_partial' => 'Saving',
      'inference' => 'Refining',
      'action_extract' => 'Finding actions',
      'extract_actions' => 'Finding actions',
      'persisting_success' => 'Saving',
      'persisting_failure' => 'Saving',
      'retry_wait' => 'Retrying soon',
      'cancelled' => 'Stopping',
      'timeout' => 'Timed out',
      _ => normalizedStage
          .replaceAll('_', ' ')
          .split(' ')
          .where((part) => part.isNotEmpty)
          .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
          .join(' '),
    };
  }

  return switch (fallbackStatus) {
    AiNoteStatus.queued => 'Queued',
    AiNoteStatus.processing => 'Refining',
    AiNoteStatus.retrying => 'Retrying soon',
    AiNoteStatus.failed => 'Needs retry',
    AiNoteStatus.succeeded => 'Ready',
    _ => 'AI status',
  };
}
