enum AiCalibrationState {
  neverRun('never_run'),
  running('running'),
  ready('ready'),
  failed('failed');

  const AiCalibrationState(this.value);

  final String value;

  static AiCalibrationState fromValue(String? value) {
    return AiCalibrationState.values.firstWhere(
      (item) => item.value == value,
      orElse: () => AiCalibrationState.neverRun,
    );
  }
}
