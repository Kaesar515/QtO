import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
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
  final selectedBackend = AiBackendType.fromValue(value);
  return backgroundNoteBackendForSelection(
    modelId: activeModelId ?? '',
    selectedBackend: selectedBackend,
    androidVulkanBf16ShadersEnabled: androidVulkanBf16ShadersEnabled,
  ).label;
}

String? aiNoteFlowLabelForNote({
  required Note note,
  required AiNoteQueueStatus? queueStatus,
  required String? noteBackendLabel,
}) {
  return aiNoteFlowLabel(
    noteId: note.id,
    aiStatus: note.aiStatus,
    queueStatus: queueStatus,
    noteBackendLabel: noteBackendLabel,
  );
}

String? aiNoteFlowLabel({
  required int noteId,
  required String aiStatus,
  required AiNoteQueueStatus? queueStatus,
  required String? noteBackendLabel,
}) {
  final backend = noteBackendLabel?.trim();
  final activeNoteId = queueStatus?.activeNoteId;
  if (activeNoteId == noteId) {
    final parts = <String>[
      _stageLabel(queueStatus?.activeStage, fallbackStatus: aiStatus),
      if ((queueStatus?.activeAttempt ?? 1) > 1)
        'attempt ${queueStatus!.activeAttempt}',
      if ((queueStatus?.activeElapsedMs ?? 0) > 0)
        '${((queueStatus!.activeElapsedMs!) / 1000).round()}s',
      if (backend != null && backend.isNotEmpty) backend,
    ];
    return parts.join(' | ');
  }

  final queuedIds = queueStatus?.queuedNoteIds ?? const <int>[];
  final queuedIndex = queuedIds.indexOf(noteId);
  if (queuedIndex >= 0) {
    final parts = <String>[
      'Queued #${queuedIndex + 1}',
      if (backend != null && backend.isNotEmpty) backend,
    ];
    return parts.join(' | ');
  }

  if (aiStatus == AiNoteStatus.queued ||
      aiStatus == AiNoteStatus.processing ||
      aiStatus == AiNoteStatus.retrying ||
      aiStatus == AiNoteStatus.failed) {
    final parts = <String>[
      _stageLabel(null, fallbackStatus: aiStatus),
      if (backend != null && backend.isNotEmpty) backend,
    ];
    return parts.join(' | ');
  }

  return null;
}

String _stageLabel(String? stage, {required String fallbackStatus}) {
  final normalizedStage = stage?.trim().toLowerCase();
  if (normalizedStage != null && normalizedStage.isNotEmpty) {
    return switch (normalizedStage) {
      'queued' => 'Queued',
      'processing' => 'Preparing',
      'refine_only' => 'Refining note',
      'persisting_partial' => 'Saving refinement',
      'inference' => 'Running model',
      'action_extract' => 'Extracting actions',
      'persisting_success' => 'Saving result',
      'persisting_failure' => 'Saving failure',
      'retry_wait' => 'Waiting to retry',
      'cancelled' => 'Cancelling',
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
    AiNoteStatus.processing => 'Processing',
    AiNoteStatus.retrying => 'Waiting to retry',
    AiNoteStatus.failed => 'Failed',
    AiNoteStatus.succeeded => 'Done',
    _ => 'AI status',
  };
}
