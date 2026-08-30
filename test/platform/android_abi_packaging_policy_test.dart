import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android packaging excludes unsupported 32-bit native ABIs', () async {
    final appGradle = await File('android/app/build.gradle').readAsString();

    expect(appGradle, contains('abiFilters "arm64-v8a"'));
    expect(appGradle, contains('"lib/armeabi-v7a/**"'));
    expect(appGradle, contains('"lib/x86/**"'));
    expect(appGradle, contains('"lib/x86_64/**"'));
    expect(appGradle, contains('if (!includeX8664)'));
  });

  test('Android LiteRT core build retains engine registration', () async {
    final buildScript =
        await File('native/ai_core/build_native.ps1').readAsString();

    expect(
      buildScript,
      contains('MindFlow Android engine registration retention'),
    );
    expect(
      buildScript,
      contains('LiteRTLM::Runtime::Core::EngineImpl'),
    );
    expect(buildScript, contains('-Wl,--whole-archive'));
    expect(buildScript, contains('-Wl,--no-whole-archive'));
    expect(buildScript, contains('runtime_util_log_tensor_buffer STATIC'));
    expect(
      buildScript,
      contains(
        'runtime_executor_llm_litert_npu_compiled_model_executor_utils STATIC',
      ),
    );
    expect(buildScript, contains('_engine_registerer_'));
    expect(
      buildScript,
      contains('does not retain the LiteRT engine registration object'),
    );
  });
}
