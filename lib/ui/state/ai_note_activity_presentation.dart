import 'package:flutter/material.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/state/ai_runtime_localizations.dart';

class AiNoteActivityPresentation {
  const AiNoteActivityPresentation({
    required this.title,
    required this.message,
    required this.accent,
    required this.icon,
    required this.showPulse,
    required this.showsFailureActions,
  });

  final String title;
  final String message;
  final Color accent;
  final IconData icon;
  final bool showPulse;
  final bool showsFailureActions;
}

AiNoteActivityPresentation deriveAiNoteActivityPresentation(
  BuildContext context, {
  required Note note,
  required AiCoolingStatus coolingStatus,
  required AiRuntimeControlStatus runtimeControlStatus,
  AiNoteQueueStatus? queueStatus,
  AiWorkSchedulerStatus? workStatus,
}) {
  final theme = Theme.of(context);
  final l10n = appL10n(context);
  final status = note.aiStatus;
  final aiError = note.aiError?.trim();
  final waitingStatus = status == AiNoteStatus.processing ||
      status == AiNoteStatus.queued ||
      status == AiNoteStatus.retrying;
  final runtimeUnloaded =
      runtimeControlStatus.residency == AiRuntimeResidency.unloaded &&
      !aiRuntimeHasActiveNoteWork(
        queueStatus: queueStatus,
        workStatus: workStatus,
      );
  final coolingOverride = coolingStatus.kind == AiCoolingStatusKind.hot ||
      coolingStatus.kind == AiCoolingStatusKind.critical ||
      coolingStatus.kind == AiCoolingStatusKind.quickBreak;

  if (runtimeUnloaded && waitingStatus) {
    return AiNoteActivityPresentation(
      title: l10n.aiRuntimeStatusUnloaded,
      message: l10n.aiInboxLoadToContinuePendingWork,
      accent: theme.colorScheme.onSurface.withValues(alpha: 0.78),
      icon: Icons.eject_rounded,
      showPulse: false,
      showsFailureActions: false,
    );
  }

  if (coolingOverride && waitingStatus) {
    return AiNoteActivityPresentation(
      title: localizedAiCoolingLabel(context, coolingStatus),
      message: localizedAiCoolingTimerLabel(context, coolingStatus) ??
          localizedAiCoolingMessage(context, coolingStatus) ??
          l10n.aiReviewStatusProcessingMessage,
      accent: AppTheme.primary,
      icon: localizedAiCoolingIcon(coolingStatus),
      showPulse: false,
      showsFailureActions: false,
    );
  }

  if (status == AiNoteStatus.failed) {
    return AiNoteActivityPresentation(
      title: l10n.aiReviewStatusNeedsAnotherTry,
      message: aiError?.isNotEmpty == true
          ? aiError!
          : l10n.aiReviewStatusFailedMessage,
      accent: Colors.redAccent,
      icon: Icons.error_outline_rounded,
      showPulse: false,
      showsFailureActions: true,
    );
  }

  if (status == AiNoteStatus.retrying) {
    return AiNoteActivityPresentation(
      title: l10n.aiReviewStatusRetryingOnce,
      message: aiError?.isNotEmpty == true
          ? aiError!
          : l10n.aiReviewStatusProcessingMessage,
      accent: AppTheme.primary,
      icon: Icons.refresh_rounded,
      showPulse: false,
      showsFailureActions: false,
    );
  }

  if (status == AiNoteStatus.processing) {
    return AiNoteActivityPresentation(
      title: l10n.aiReviewStatusWorking,
      message: aiError?.isNotEmpty == true
          ? aiError!
          : l10n.aiReviewStatusProcessingMessage,
      accent: AppTheme.primary,
      icon: Icons.hourglass_top_rounded,
      showPulse: true,
      showsFailureActions: false,
    );
  }

  if (status == AiNoteStatus.queued) {
    return AiNoteActivityPresentation(
      title: l10n.aiReviewStatusQueued,
      message: aiError?.isNotEmpty == true
          ? aiError!
          : l10n.aiReviewStatusProcessingMessage,
      accent: AppTheme.primary,
      icon: Icons.hourglass_empty_rounded,
      showPulse: false,
      showsFailureActions: false,
    );
  }

  return AiNoteActivityPresentation(
    title: l10n.aiReviewStatusLabel,
    message: aiError?.isNotEmpty == true ? aiError! : l10n.aiReviewStatusLabel,
    accent: theme.colorScheme.onSurface,
    icon: Icons.auto_awesome,
    showPulse: false,
    showsFailureActions: false,
  );
}
