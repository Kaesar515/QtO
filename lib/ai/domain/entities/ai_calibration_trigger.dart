enum AiCalibrationTrigger {
  firstLaunch('first_launch'),
  appUpdate('app_update'),
  modelChange('model_change'),
  osChange('os_change'),
  manualRerun('manual_rerun'),
  backendFailure('backend_failure'),
  thermalRecheck('thermal_recheck');

  const AiCalibrationTrigger(this.value);

  final String value;
}
