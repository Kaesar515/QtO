enum AiPerformanceMode {
  balanced('balanced', 'Balanced'),
  fastestResponse('fastest_response', 'Fastest response'),
  batterySaver('battery_saver', 'Battery saver'),
  stable('stable', 'Stable');

  const AiPerformanceMode(this.value, this.label);

  final String value;
  final String label;

  static AiPerformanceMode fromValue(String? value) {
    return AiPerformanceMode.values.firstWhere(
      (item) => item.value == value,
      orElse: () => AiPerformanceMode.balanced,
    );
  }
}
