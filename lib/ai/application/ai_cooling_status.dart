import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

enum AiCoolingStatusKind {
  none,
  quickBreak,
  warm,
  hot,
  critical,
}

class AiCoolingStatus {
  const AiCoolingStatus({
    required this.kind,
    this.label,
    this.message,
    this.timerLabel,
  });

  final AiCoolingStatusKind kind;
  final String? label;
  final String? message;
  final String? timerLabel;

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

final aiCoolingStatusProvider = Provider.autoDispose<AiCoolingStatus>((ref) {
  final queueStatus = ref.watch(aiNoteQueueStatusProvider).valueOrNull;
  final thermalState = ref.watch(aiThermalGuardStateProvider).valueOrNull;
  return buildAiCoolingStatus(
    thermalState: thermalState,
    queueStatus: queueStatus,
  );
});
