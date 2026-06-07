import 'package:mind_flow/ai/domain/entities/ai_calibration_trigger.dart';

enum AiStartupMaintenanceMode {
  skip,
  calibration,
}

class AiStartupMaintenanceDecision {
  const AiStartupMaintenanceDecision({
    required this.mode,
    required this.reason,
  });

  final AiStartupMaintenanceMode mode;
  final String reason;
}

AiStartupMaintenanceDecision decideAiStartupMaintenance({
  required bool aiEnabled,
  required AiCalibrationTrigger? calibrationTrigger,
  String? calibrationBlockedReason,
}) {
  if (!aiEnabled) {
    return const AiStartupMaintenanceDecision(
      mode: AiStartupMaintenanceMode.skip,
      reason: 'ai_disabled',
    );
  }
  final blockedReason = calibrationBlockedReason?.trim();
  if (blockedReason != null && blockedReason.isNotEmpty) {
    return AiStartupMaintenanceDecision(
      mode: AiStartupMaintenanceMode.skip,
      reason: blockedReason,
    );
  }
  if (calibrationTrigger != null) {
    return const AiStartupMaintenanceDecision(
      mode: AiStartupMaintenanceMode.calibration,
      reason: 'calibration_required',
    );
  }
  return const AiStartupMaintenanceDecision(
    mode: AiStartupMaintenanceMode.skip,
    reason: 'passive_warmup_not_needed',
  );
}
