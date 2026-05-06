import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_model_runtime_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';

void main() {
  group('runtime family catalog', () {
    test('registers Gemma GGUF and both LiteRT artifacts', () {
      expect(runtimeFamilyForModelId('gemma-4-e2b-it-q4_k_m'),
          aiRuntimeFamilyLlamaCppGguf);
      expect(runtimeFamilyForModelId('gemma-4-e2b-it-litert-lm'),
          aiRuntimeFamilyLiteRtLm);
      expect(runtimeFamilyForModelId('gemma-3-1b-it-litert-lm'),
          aiRuntimeFamilyLiteRtLm);
      expect(runtimeFamilyForFileName(aiGemma4GgufModelName),
          aiRuntimeFamilyLlamaCppGguf);
      expect(runtimeFamilyForFileName(aiGemma4LiteRtModelName),
          aiRuntimeFamilyLiteRtLm);
      expect(runtimeFamilyForFileName(aiGemma31bLiteRtModelName),
          aiRuntimeFamilyLiteRtLm);
    });

    test('keeps the known Gemma 3 LiteRT-LM manual file size in catalog', () {
      final gemma3Definition =
          managedModelDefinitionById('gemma-3-1b-it-litert-lm');

      expect(aiModelExpectedSizes[aiGemma31bLiteRtModelName], 584417280);
      expect(gemma3Definition, isNotNull);
      expect(gemma3Definition!.expectedSizeBytes, 584417280);
    });
  });

  group('compatibleBackendsForRuntimeFamily', () {
    test('returns llama-family backends for GGUF', () {
      expect(
        compatibleBackendsForRuntimeFamily(aiRuntimeFamilyLlamaCppGguf),
        const <AiBackendType>[
          AiBackendType.llamaVulkan,
          AiBackendType.llamaCpu,
          AiBackendType.androidQnnNpu,
        ],
      );
    });

    test('returns LiteRT backend only for LiteRT runtime family', () {
      expect(
        compatibleBackendsForRuntimeFamily(aiRuntimeFamilyLiteRtLm),
        const <AiBackendType>[AiBackendType.androidLiteRtLm],
      );
    });

    test('rejects unknown runtime families', () {
      expect(
        () => compatibleBackendsForRuntimeFamily('mystery_runtime'),
        throwsA(isA<AiModelRuntimePolicyError>()),
      );
    });
  });

  group('backend/model pairing guards', () {
    test('accepts matching GGUF and LiteRT pairings', () {
      expect(
        () => ensureBackendMatchesModelId(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          backend: AiBackendType.llamaCpu,
        ),
        returnsNormally,
      );
      expect(
        () => ensureBackendMatchesModelFileName(
          modelFileName: aiGemma4LiteRtModelName,
          backend: AiBackendType.androidLiteRtLm,
        ),
        returnsNormally,
      );
    });

    test('rejects wrong backend for model family', () {
      expect(
        () => ensureBackendMatchesModelId(
          modelId: 'gemma-4-e2b-it-litert-lm',
          backend: AiBackendType.llamaCpu,
        ),
        throwsA(isA<AiModelRuntimePolicyError>()),
      );
      expect(
        () => ensureBackendMatchesModelFileName(
          modelFileName: aiGemma4GgufModelName,
          backend: AiBackendType.androidLiteRtLm,
        ),
        throwsA(isA<AiModelRuntimePolicyError>()),
      );
    });

    test('rejects unknown model ids and file names', () {
      expect(
        () => runtimeFamilyForModelIdOrThrow('unknown-model'),
        throwsA(isA<AiModelRuntimePolicyError>()),
      );
      expect(
        () => runtimeFamilyForModelFileNameOrThrow('unknown-model.bin'),
        throwsA(isA<AiModelRuntimePolicyError>()),
      );
    });
  });

  group('default and repaired backends', () {
    test('chooses model-family defaults for model ids and file names', () {
      expect(
        defaultBackendForModelId('gemma-4-e2b-it-litert-lm'),
        AiBackendType.androidLiteRtLm,
      );
      expect(
        defaultBackendForModelId('gemma-4-e2b-it-q4_k_m'),
        AiBackendType.llamaCpu,
      );
      expect(
        defaultBackendForModelFileName(aiGemma4LiteRtModelName),
        AiBackendType.androidLiteRtLm,
      );
      expect(
        defaultBackendForModelFileName(aiGemma4GgufModelName),
        AiBackendType.llamaCpu,
      );
    });

    test('repairs incompatible saved backends to the model-family default', () {
      expect(
        repairBackendForModelId(
          modelId: 'gemma-4-e2b-it-litert-lm',
          currentBackend: AiBackendType.llamaCpu,
        ),
        AiBackendType.androidLiteRtLm,
      );
      expect(
        repairBackendForModelFileName(
          modelFileName: aiGemma4GgufModelName,
          currentBackend: AiBackendType.androidLiteRtLm,
        ),
        AiBackendType.llamaCpu,
      );
    });

    test('keeps compatible saved backends unchanged', () {
      expect(
        repairBackendForModelId(
          modelId: 'gemma-4-e2b-it-litert-lm',
          currentBackend: AiBackendType.androidLiteRtLm,
        ),
        AiBackendType.androidLiteRtLm,
      );
      expect(
        repairBackendForModelFileName(
          modelFileName: aiGemma4GgufModelName,
          currentBackend: AiBackendType.llamaCpu,
        ),
        AiBackendType.llamaCpu,
      );
    });
  });

  group('runtime capability gating', () {
    test('fails closed for LiteRT-LM when native runtime does not support it',
        () {
      expect(
        unsupportedReasonForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-litert-lm',
          nativeRuntimeInfo: const <String, Object?>{
            'supportsLiteRtLmRuntime': false,
            'liteRtLmRuntimeUnavailableReason':
                'LiteRT-LM is not packaged/implemented in this repo snapshot.',
          },
        ),
        'LiteRT-LM is not packaged/implemented in this repo snapshot.',
      );
    });

    test('fails closed for LiteRT-LM when native capability signal is absent',
        () {
      expect(
        unsupportedReasonForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-litert-lm',
          nativeRuntimeInfo: const <String, Object?>{},
        ),
        aiLiteRtLmUnsupportedReason,
      );
    });

    test('surfaces the native bridge load error for LiteRT-LM when present', () {
      expect(
        unsupportedReasonForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-litert-lm',
          nativeRuntimeInfo: const <String, Object?>{
            'available': false,
            'error':
                'Failed to load dynamic library libmindflow_ai.so because liblitert_lm_c_api.so could not resolve _Unwind_Resume.',
          },
        ),
        'Failed to load dynamic library libmindflow_ai.so because liblitert_lm_c_api.so could not resolve _Unwind_Resume.',
      );
    });

    test('allows LiteRT-LM when native runtime support is explicit', () {
      expect(
        unsupportedReasonForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-litert-lm',
          nativeRuntimeInfo: const <String, Object?>{
            'supportsLiteRtLmRuntime': true,
          },
        ),
        isNull,
      );
    });

    test('does not block GGUF models on the LiteRT capability signal alone',
        () {
      expect(
        unsupportedReasonForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          nativeRuntimeInfo: const <String, Object?>{
            'supportsLiteRtLmRuntime': false,
          },
        ),
        isNull,
      );
    });
  });

  group('model-aware backend visibility', () {
    test('shows only the LiteRT backend for supported LiteRT models', () {
      expect(
        backendsForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-litert-lm',
          nativeRuntimeInfo: const <String, Object?>{
            'supportsLiteRtLmRuntime': true,
          },
          isAndroidPlatform: true,
        ),
        const <AiBackendType>[AiBackendType.androidLiteRtLm],
      );
    });

    test('hides LiteRT backend when the native runtime does not support it',
        () {
      expect(
        backendsForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-litert-lm',
          nativeRuntimeInfo: const <String, Object?>{
            'supportsLiteRtLmRuntime': false,
          },
          isAndroidPlatform: true,
        ),
        isEmpty,
      );
    });

    test('keeps GGUF backends for the GGUF model family', () {
      expect(
        backendsForModelIdInCurrentRuntime(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          nativeRuntimeInfo: const <String, Object?>{},
          isAndroidPlatform: true,
        ),
        const <AiBackendType>[
          AiBackendType.llamaCpu,
          AiBackendType.llamaVulkan,
          AiBackendType.androidQnnNpu,
        ],
      );
    });
  });
}
