enum AiFailureCategory {
  timeout('timeout'),
  unavailable('unavailable'),
  invalidResponse('invalid_response'),
  unclearInput('unclear_input'),
  unknown('unknown');

  const AiFailureCategory(this.value);

  final String value;
}
