class AiRuntimeBenchmarkCase {
  const AiRuntimeBenchmarkCase({
    required this.id,
    required this.operationMode,
    required this.prompt,
    required this.maxGenTokens,
  });

  final String id;
  final String operationMode;
  final String prompt;
  final int maxGenTokens;
}
