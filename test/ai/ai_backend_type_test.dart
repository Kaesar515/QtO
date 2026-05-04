import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';

void main() {
  group('AiBackendType.tryFromValue', () {
    test('returns null for unknown backend values', () {
      expect(AiBackendType.tryFromValue('llama_vulcan'), isNull);
      expect(AiBackendType.tryFromValue(null), isNull);
    });

    test('returns the matching backend for known values', () {
      expect(
        AiBackendType.tryFromValue(AiBackendType.llamaCpu.value),
        AiBackendType.llamaCpu,
      );
      expect(
        AiBackendType.tryFromValue(AiBackendType.llamaVulkan.value),
        AiBackendType.llamaVulkan,
      );
      expect(
        AiBackendType.tryFromValue(AiBackendType.androidLiteRtLm.value),
        AiBackendType.androidLiteRtLm,
      );
    });
  });

  group('AiBackendType.fromValue', () {
    test('keeps CPU as the explicit fallback for unknown values', () {
      expect(
        AiBackendType.fromValue('llama_vulcan'),
        AiBackendType.llamaCpu,
      );
    });
  });
}
