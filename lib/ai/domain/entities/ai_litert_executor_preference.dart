enum AiLiteRtExecutorPreference {
  auto,
  cpu,
  gpu,
}

extension AiLiteRtExecutorPreferenceX on AiLiteRtExecutorPreference {
  String get value => switch (this) {
        AiLiteRtExecutorPreference.auto => 'auto',
        AiLiteRtExecutorPreference.cpu => 'cpu',
        AiLiteRtExecutorPreference.gpu => 'gpu',
      };

  static AiLiteRtExecutorPreference fromValue(String? value) {
    return switch (value) {
      'cpu' => AiLiteRtExecutorPreference.cpu,
      'gpu' => AiLiteRtExecutorPreference.gpu,
      _ => AiLiteRtExecutorPreference.auto,
    };
  }
}
