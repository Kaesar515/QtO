class AiDisabledException implements Exception {
  const AiDisabledException([
    this.message = 'Local AI is disabled.',
  ]);

  final String message;

  @override
  String toString() => message;
}
