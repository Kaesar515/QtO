import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ffi/ffi.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/ffi_bridge.dart';

void main() {
  group('LiteRT residency key helpers', () {
    test('ignores timeout-only differences for LiteRT residency', () {
      final baseline = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=cpu;litert_timeout_ms=180000',
      );
      final timeoutChanged = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=cpu;litert_timeout_ms=45000',
      );

      expect(timeoutChanged, baseline);
    });

    test('changes when executor changes', () {
      final cpu = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=cpu',
      );
      final gpu = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=gpu',
      );

      expect(gpu, isNot(cpu));
    });

    test('changes when LiteRT vision executor changes', () {
      final cpuVision = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile:
            'standard;litert_executor=cpu;litert_vision_executor=cpu',
      );
      final gpuVision = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile:
            'standard;litert_executor=cpu;litert_vision_executor=gpu',
      );

      expect(gpuVision, isNot(cpuVision));
    });

    test('changes when litert_context changes', () {
      final small = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=cpu;litert_context=1024',
      );
      final large = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
        backendType: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=cpu;litert_context=2048',
      );

      expect(large, isNot(small));
    });

    test('keeps non-LiteRT backends keyed only by model path and backend', () {
      final cpu = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
        backendType: AiBackendType.llamaCpu,
        runtimeProfile: 'standard',
      );
      final cpuTimeout = modelResidencyKeyForTesting(
        modelPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
        backendType: AiBackendType.llamaCpu,
        runtimeProfile: 'background_low_impact;litert_timeout_ms=45000',
      );

      expect(cpuTimeout, cpu);
    });
  });

  group('FfiBridge.loadModelWithBackend', () {
    test('reuses LiteRT residency for request-only profile changes', () {
      var loadCalls = 0;
      final appliedProfiles = <String>[];
      final bridge = FfiBridge.test(
        loadModelWithBackendProfile: (handle, modelPath, backendType, profile) {
          loadCalls++;
          return 0;
        },
        setRuntimeProfile: (handle, profile) {
          appliedProfiles.add(profile.toDartString());
          return 0;
        },
      );

      expect(
        bridge.loadModelWithBackend(
          '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
          AiBackendType.androidLiteRtLm,
          runtimeProfile: 'standard;litert_executor=cpu;litert_timeout_ms=180000',
        ),
        isTrue,
      );
      expect(
        bridge.loadModelWithBackend(
          '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
          AiBackendType.androidLiteRtLm,
          runtimeProfile:
              'standard;litert_executor=cpu;litert_timeout_ms=45000',
        ),
        isTrue,
      );

      expect(loadCalls, 1);
      expect(
        appliedProfiles,
        contains(
          'standard;litert_executor=cpu;litert_timeout_ms=45000',
        ),
      );
    });

    test('reloads when LiteRT executor changes', () {
      var loadCalls = 0;
      final bridge = FfiBridge.test(
        loadModelWithBackendProfile: (handle, modelPath, backendType, profile) {
          loadCalls++;
          return 0;
        },
        setRuntimeProfile: (handle, profile) => 0,
      );

      expect(
        bridge.loadModelWithBackend(
          '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
          AiBackendType.androidLiteRtLm,
          runtimeProfile: 'standard;litert_executor=cpu',
        ),
        isTrue,
      );
      expect(
        bridge.loadModelWithBackend(
          '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
          AiBackendType.androidLiteRtLm,
          runtimeProfile: 'standard;litert_executor=gpu',
        ),
        isTrue,
      );

      expect(loadCalls, 2);
    });

    test('reloads when LiteRT context changes', () {
      var loadCalls = 0;
      final bridge = FfiBridge.test(
        loadModelWithBackendProfile: (handle, modelPath, backendType, profile) {
          loadCalls++;
          return 0;
        },
        setRuntimeProfile: (handle, profile) => 0,
      );

      expect(
        bridge.loadModelWithBackend(
          '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
          AiBackendType.androidLiteRtLm,
          runtimeProfile: 'standard;litert_executor=cpu;litert_context=1024',
        ),
        isTrue,
      );
      expect(
        bridge.loadModelWithBackend(
          '/tmp/gemma-4-E2B-it-Q4_K_M.litertlm',
          AiBackendType.androidLiteRtLm,
          runtimeProfile: 'standard;litert_executor=cpu;litert_context=2048',
        ),
        isTrue,
      );

      expect(loadCalls, 2);
    });
  });

  group('multimodal image payload helpers', () {
    test('preserves image path and bytes for native payloads', () {
      final payloads = buildNativeImagePayloadsForTesting(
        <AiImageInput>[
          AiImageInput(
            path: '/data/user/0/com.mindflow.mind_flow/files/receipt.jpg',
            bytes: Uint8List.fromList(const <int>[1, 2, 3, 4]),
            mimeType: 'image/jpeg',
            width: 120,
            height: 80,
          ),
        ],
      );

      expect(payloads, hasLength(1));
      expect(
        payloads.single.path,
        '/data/user/0/com.mindflow.mind_flow/files/receipt.jpg',
      );
      expect(payloads.single.byteCount, 4);
    });
  });
}
