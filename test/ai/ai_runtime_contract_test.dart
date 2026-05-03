import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_runtime_contract.dart';

void main() {
  group('evaluateAiNativeRuntimeContract', () {
    test('reports aligned contract when app model and native match', () {
      final report = evaluateAiNativeRuntimeContract(
        expectedAppRuntimeVersion: 'phase8-gemma-v4',
        expectedModelRuntimeVersion: 'phase8-gemma-v4',
        nativeRuntimeInfo: const <String, Object?>{
          'available': true,
          'runtimeCompatibilityVersion': 'phase8-gemma-v4',
        },
      );

      expect(report.isAligned, isTrue);
      expect(report.hasMismatch, isFalse);
      expect(report.nativeRuntimeVersion, 'phase8-gemma-v4');
      expect(report.summary, contains('aligned'));
    });

    test('reports mismatch when native runtime version differs', () {
      final report = evaluateAiNativeRuntimeContract(
        expectedAppRuntimeVersion: 'phase8-gemma-v4',
        expectedModelRuntimeVersion: 'phase8-gemma-v4',
        nativeRuntimeInfo: const <String, Object?>{
          'available': true,
          'runtimeCompatibilityVersion': 'phase8-gemma-v3',
        },
      );

      expect(report.isAligned, isFalse);
      expect(report.hasMismatch, isTrue);
      expect(report.summary, contains('mismatch'));
      expect(report.summary, contains('phase8-gemma-v3'));
    });

    test('reports mismatch when app and model contracts disagree', () {
      final report = evaluateAiNativeRuntimeContract(
        expectedAppRuntimeVersion: 'phase8-gemma-v4',
        expectedModelRuntimeVersion: 'phase8-gemma-v3',
        nativeRuntimeInfo: const <String, Object?>{
          'available': true,
          'runtimeCompatibilityVersion': 'phase8-gemma-v4',
        },
      );

      expect(report.isAligned, isFalse);
      expect(report.hasMismatch, isTrue);
      expect(report.summary, contains('App expects'));
      expect(report.summary, contains('active model expects'));
    });

    test('reports unavailable when native contract is missing', () {
      final report = evaluateAiNativeRuntimeContract(
        expectedAppRuntimeVersion: 'phase8-gemma-v4',
        expectedModelRuntimeVersion: 'phase8-gemma-v4',
        nativeRuntimeInfo: const <String, Object?>{
          'available': false,
        },
      );

      expect(report.isAligned, isFalse);
      expect(report.hasMismatch, isFalse);
      expect(report.summary, contains('unavailable'));
    });
  });
}
