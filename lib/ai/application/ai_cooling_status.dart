import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';
import 'dart:async';

enum AiCoolingStatusKind {
  none,
  quickBreak,
  warm,
  hot,
  critical,
}

enum ThermalTopMessageAttemptResult {
  shown,
  skippedDisabled,
  skippedNoAffectedWork,
  skippedDuplicate,
  skippedNoOverlay,
}

class AiCoolingStatus {
  const AiCoolingStatus({
    required this.kind,
    this.label,
    this.message,
    this.timerLabel,
    this.blockedUntil,
  });

  final AiCoolingStatusKind kind;
  final String? label;
  final String? message;
  final String? timerLabel;
  final DateTime? blockedUntil;

  bool get isVisible => kind != AiCoolingStatusKind.none;
  bool get isThermal =>
      kind == AiCoolingStatusKind.warm ||
      kind == AiCoolingStatusKind.hot ||
      kind == AiCoolingStatusKind.critical;

  static const none = AiCoolingStatus(kind: AiCoolingStatusKind.none);
}

AiCoolingStatus buildAiCoolingStatus({
  AiThermalGuardState? thermalState,
  AiNoteQueueStatus? queueStatus,
  DateTime? now,
}) {
  final referenceNow = now ?? DateTime.now();
  if (thermalState != null) {
    final level = thermalState.snapshot.level;
    final blockedUntil = thermalState.blockedUntil;
    if (level == DeviceThermalLevel.critical ||
        level == DeviceThermalLevel.shutdown ||
        thermalState.cooldownLevel == DeviceThermalLevel.critical ||
        thermalState.cooldownLevel == DeviceThermalLevel.shutdown) {
      return AiCoolingStatus(
        kind: AiCoolingStatusKind.critical,
        label: 'Cooling down',
        message: 'Device too hot. AI is paused until it cools down.',
        timerLabel: _timerLabel(blockedUntil, referenceNow),
        blockedUntil: blockedUntil,
      );
    }
    if (level == DeviceThermalLevel.hot ||
        (blockedUntil != null &&
            thermalState.cooldownLevel == DeviceThermalLevel.hot &&
            blockedUntil.isAfter(referenceNow))) {
      return AiCoolingStatus(
        kind: AiCoolingStatusKind.hot,
        label: 'Cooling down',
        message:
            'Your device is hotter than usual. QtO is taking a short cooling break to protect performance and battery health.',
        timerLabel: _timerLabel(blockedUntil, referenceNow),
        blockedUntil: blockedUntil,
      );
    }
    if (level == DeviceThermalLevel.warm) {
      return const AiCoolingStatus(
        kind: AiCoolingStatusKind.warm,
        label: 'Device a bit warm. Safer AI mode is on.',
        message:
            'Your device is a bit warm, which is normal during local AI work. QtO will take a cooling break if needed. A short break is optional.',
      );
    }
  }

  final runtimeCooldownRemainingMs = queueStatus?.runtimeCooldownRemainingMs;
  if (runtimeCooldownRemainingMs != null && runtimeCooldownRemainingMs > 0) {
    return const AiCoolingStatus(
      kind: AiCoolingStatusKind.quickBreak,
      label: 'Quick cool-down break',
      message: 'QtO is taking a quick cool-down break between note jobs.',
    );
  }

  return AiCoolingStatus.none;
}

String? _timerLabel(DateTime? blockedUntil, DateTime now) {
  if (blockedUntil == null) {
    return null;
  }
  final remaining = blockedUntil.difference(now);
  final safeRemaining = remaining <= Duration.zero
      ? const Duration(seconds: 0)
      : remaining;
  final totalSeconds = safeRemaining.inSeconds;
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  final secondsLabel = seconds.toString().padLeft(2, '0');
  return 'Cooling down: $minutes:$secondsLabel remaining';
}

Duration thermalTopMessageDuration(AiCoolingStatusKind kind) {
  switch (kind) {
    case AiCoolingStatusKind.warm:
      return const Duration(seconds: 5);
    case AiCoolingStatusKind.hot:
      return const Duration(seconds: 8);
    case AiCoolingStatusKind.critical:
      return const Duration(seconds: 10);
    case AiCoolingStatusKind.none:
    case AiCoolingStatusKind.quickBreak:
      return const Duration(milliseconds: 2600);
  }
}

bool shouldSurfaceThermalTopMessage({
  required AiCoolingStatus next,
  AiNoteQueueStatus? queueStatus,
  AiWorkSchedulerStatus? workStatus,
}) {
  if (next.kind == AiCoolingStatusKind.critical) {
    return true;
  }

  final hasQueuedOrActiveNoteWork =
      (queueStatus?.activeNoteId != null) ||
      ((queueStatus?.queuedCount ?? 0) > 0);
  if (hasQueuedOrActiveNoteWork) {
    return true;
  }

  final activeTypes = workStatus?.activeWorkTypes ?? const <AiWorkType>[];
  if (activeTypes.contains(AiWorkType.benchmark)) {
    return false;
  }

  return activeTypes.contains(AiWorkType.chatInteractive) ||
      activeTypes.contains(AiWorkType.noteRefine) ||
      activeTypes.contains(AiWorkType.noteRetry);
}

bool shouldShowThermalTopMessage(
  AiCoolingStatus? previous,
  AiCoolingStatus next, {
  required bool messagesEnabled,
  AiNoteQueueStatus? queueStatus,
  AiWorkSchedulerStatus? workStatus,
}) {
  return evaluateThermalTopMessageAttempt(
        previous,
        next,
        messagesEnabled: messagesEnabled,
        hasOverlay: true,
        queueStatus: queueStatus,
        workStatus: workStatus,
      ) ==
      ThermalTopMessageAttemptResult.shown;
}

ThermalTopMessageAttemptResult evaluateThermalTopMessageAttempt(
  AiCoolingStatus? previous,
  AiCoolingStatus next, {
  required bool messagesEnabled,
  required bool hasOverlay,
  AiNoteQueueStatus? queueStatus,
  AiWorkSchedulerStatus? workStatus,
}) {
  final nextNeedsNotification =
      next.kind == AiCoolingStatusKind.warm ||
      next.kind == AiCoolingStatusKind.hot ||
      next.kind == AiCoolingStatusKind.critical;
  if (!nextNeedsNotification) {
    return ThermalTopMessageAttemptResult.skippedDuplicate;
  }
  if (next.kind != AiCoolingStatusKind.critical && !messagesEnabled) {
    return ThermalTopMessageAttemptResult.skippedDisabled;
  }
  if (!shouldSurfaceThermalTopMessage(
    next: next,
    queueStatus: queueStatus,
    workStatus: workStatus,
  )) {
    return ThermalTopMessageAttemptResult.skippedNoAffectedWork;
  }
  if (previous?.kind == next.kind) {
    return ThermalTopMessageAttemptResult.skippedDuplicate;
  }
  if (!hasOverlay) {
    return ThermalTopMessageAttemptResult.skippedNoOverlay;
  }
  return ThermalTopMessageAttemptResult.shown;
}

final aiCoolingTickerProvider = StreamProvider.autoDispose<int>((ref) {
  final controller = StreamController<int>();
  var tick = 0;
  controller.add(tick);
  final timer = Timer.periodic(const Duration(seconds: 1), (_) {
    if (!controller.isClosed) {
      controller.add(++tick);
    }
  });
  ref.onDispose(() {
    timer.cancel();
    controller.close();
  });
  return controller.stream;
});

final aiCoolingStatusProvider = Provider.autoDispose<AiCoolingStatus>((ref) {
  final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
  final thermalState = ref.watch(aiThermalGuardStateProvider).valueOrNull;
  final preview = buildAiCoolingStatus(
    thermalState: thermalState,
    queueStatus: queueStatus,
  );
  final hasLiveTimer =
      preview.timerLabel != null ||
      ((queueStatus?.runtimeCooldownRemainingMs ?? 0) > 0);
  if (hasLiveTimer) {
    ref.watch(aiCoolingTickerProvider);
  }
  return buildAiCoolingStatus(
    thermalState: thermalState,
    queueStatus: queueStatus,
  );
});
