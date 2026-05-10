import 'package:flutter/material.dart';
import 'package:mind_flow/ai/application/ai_cooling_status.dart';
import 'package:mind_flow/ai/application/ai_runtime_control.dart';
import 'package:mind_flow/l10n/app_l10n.dart';

String localizedAiCoolingLabel(
  BuildContext context,
  AiCoolingStatus coolingStatus,
) {
  final l10n = appL10n(context);
  return switch (coolingStatus.kind) {
    AiCoolingStatusKind.none => '',
    AiCoolingStatusKind.quickBreak => l10n.aiCoolingQuickBreakLabel,
    AiCoolingStatusKind.warm => l10n.aiCoolingWarmLabel,
    AiCoolingStatusKind.hot || AiCoolingStatusKind.critical =>
      l10n.aiCoolingDownLabel,
  };
}

String? localizedAiCoolingMessage(
  BuildContext context,
  AiCoolingStatus coolingStatus,
) {
  final l10n = appL10n(context);
  return switch (coolingStatus.kind) {
    AiCoolingStatusKind.none => null,
    AiCoolingStatusKind.quickBreak => l10n.aiCoolingQuickBreakMessage,
    AiCoolingStatusKind.warm => l10n.aiCoolingWarmMessage,
    AiCoolingStatusKind.hot => l10n.aiCoolingHotMessage,
    AiCoolingStatusKind.critical => l10n.aiCoolingCriticalMessage,
  };
}

String? localizedAiCoolingTimerLabel(
  BuildContext context,
  AiCoolingStatus coolingStatus,
) {
  final blockedUntil = coolingStatus.blockedUntil;
  if (blockedUntil == null) {
    return coolingStatus.timerLabel;
  }
  final remaining = blockedUntil.difference(DateTime.now());
  final safeRemaining = remaining <= Duration.zero
      ? const Duration(seconds: 0)
      : remaining;
  final totalSeconds = safeRemaining.inSeconds;
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  final timeLabel = '$minutes:${seconds.toString().padLeft(2, '0')}';
  return appL10n(context).aiCoolingTimerRemaining(timeLabel);
}

IconData localizedAiCoolingIcon(AiCoolingStatus coolingStatus) {
  return switch (coolingStatus.kind) {
    AiCoolingStatusKind.warm ||
    AiCoolingStatusKind.hot ||
    AiCoolingStatusKind.critical => Icons.device_thermostat_rounded,
    AiCoolingStatusKind.quickBreak => Icons.hourglass_top_rounded,
    AiCoolingStatusKind.none => Icons.auto_awesome,
  };
}

String localizedAiRuntimeActionLabel(
  BuildContext context,
  AiRuntimeControlAction action,
) {
  final l10n = appL10n(context);
  return switch (action) {
    AiRuntimeControlAction.load => l10n.aiRuntimeLoadAction,
    AiRuntimeControlAction.unload => l10n.aiRuntimeUnloadAction,
    AiRuntimeControlAction.pauseQueue => l10n.aiRuntimePauseQueueAction,
    AiRuntimeControlAction.resumeQueue => l10n.aiRuntimeResumeQueueAction,
    AiRuntimeControlAction.none => '',
  };
}

String localizedAiRuntimeStatusLabel(
  BuildContext context,
  AiRuntimeControlPresentation presentation, {
  AiCoolingStatus? coolingStatus,
}) {
  final l10n = appL10n(context);
  return switch (presentation.statusKind) {
    AiRuntimeControlStatusKind.cooling => coolingStatus == null
        ? presentation.statusLabel
        : localizedAiCoolingLabel(context, coolingStatus),
    AiRuntimeControlStatusKind.resting => l10n.aiRuntimeStatusResting,
    AiRuntimeControlStatusKind.loading => l10n.aiRuntimeStatusLoading,
    AiRuntimeControlStatusKind.unloading => l10n.aiRuntimeStatusUnloading,
    AiRuntimeControlStatusKind.loaded => l10n.aiRuntimeStatusLoaded,
    AiRuntimeControlStatusKind.unloaded => l10n.aiRuntimeStatusUnloaded,
  };
}
