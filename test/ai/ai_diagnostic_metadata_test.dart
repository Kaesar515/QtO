import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_diagnostic_metadata.dart';

void main() {
  test('preserves known stage codes and rejects arbitrary model text', () {
    expect(diagnosticAiStage('timeout'), 'timeout');
    expect(diagnosticAiStage('inference_exception'), 'inference_exception');
    expect(diagnosticAiStage('completed'), 'completed');
    expect(diagnosticAiStage('private-stage-sentinel'), 'unknown');
    expect(diagnosticAiStage('timeout private-note'), 'unknown');
    expect(diagnosticAiStage(''), 'unknown');
  });
}
