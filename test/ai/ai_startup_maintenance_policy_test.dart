import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_startup_maintenance_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_trigger.dart';

void main() {
  test('disabled AI skips startup maintenance', () {
    final decision = decideAiStartupMaintenance(
      aiEnabled: false,
      calibrationTrigger: AiCalibrationTrigger.firstLaunch,
    );

    expect(decision.mode, AiStartupMaintenanceMode.skip);
    expect(decision.reason, 'ai_disabled');
  });

  test('enabled AI keeps required calibration', () {
    final decision = decideAiStartupMaintenance(
      aiEnabled: true,
      calibrationTrigger: AiCalibrationTrigger.appUpdate,
    );

    expect(decision.mode, AiStartupMaintenanceMode.calibration);
    expect(decision.reason, 'calibration_required');
  });

  test('enabled AI skips passive warmup when calibration is not required', () {
    final decision = decideAiStartupMaintenance(
      aiEnabled: true,
      calibrationTrigger: null,
    );

    expect(decision.mode, AiStartupMaintenanceMode.skip);
    expect(decision.reason, 'passive_warmup_not_needed');
  });

  test('enabled AI skips failed calibration until manual recheck', () {
    final decision = decideAiStartupMaintenance(
      aiEnabled: true,
      calibrationTrigger: null,
      calibrationBlockedReason: 'failed_requires_manual_recheck',
    );

    expect(decision.mode, AiStartupMaintenanceMode.skip);
    expect(decision.reason, 'failed_requires_manual_recheck');
  });
}
