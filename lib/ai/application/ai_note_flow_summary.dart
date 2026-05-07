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
  if (activeNoteId == noteId) {
    final coolingLabel = _coolingLabelForNote(coolingStatus);
    if (coolingLabel != null) {
      return coolingLabel;
    }
    return _stageLabel(queueStatus?.activeStage, fallbackStatus: aiStatus);
  }

  final queuedIds = queueStatus?.queuedNoteIds ?? const <int>[];
  if (queuedIds.contains(noteId)) {
    final coolingLabel = _coolingLabelForNote(coolingStatus);
    if (coolingLabel != null) {
      return coolingLabel;
    }
    return 'Queued';
  }

  if (aiStatus == AiNoteStatus.queued ||
      aiStatus == AiNoteStatus.processing ||
      aiStatus == AiNoteStatus.retrying ||
      aiStatus == AiNoteStatus.failed) {
    return _stageLabel(null, fallbackStatus: aiStatus);
  }

  return null;
}

String? _coolingLabelForNote(AiCoolingStatus coolingStatus) {
  return switch (coolingStatus.kind) {
    AiCoolingStatusKind.none => null,
    AiCoolingStatusKind.quickBreak => 'Quick cool-down break',
    AiCoolingStatusKind.warm => 'Safer AI mode',
    AiCoolingStatusKind.hot => 'Cooling down',
    AiCoolingStatusKind.critical => 'Cooling down',
  };
}

String _stageLabel(String? stage, {required String fallbackStatus}) {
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
