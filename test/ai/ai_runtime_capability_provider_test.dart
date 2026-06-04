import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/application/ai_note_processor.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';

void main() {
  test(
      'aiRuntimeCapabilitiesProvider enables image chat only after a matching probe passes',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = AiRuntimeRepository(db);
    await repository.ensureBundledModelsSeeded();
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.ready,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      installedAt: DateTime(2026, 6, 1, 23),
    );
    await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: AiOrchestrator(),
      managedModelDownloader: _NoopManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': false,
      },
      isAndroidRuntimeOverride: true,
    );
    await repository.upsertSelection(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      selectedBackend: AiBackendType.androidLiteRtLm,
      rankedBackends: const <AiBackendType>[AiBackendType.androidLiteRtLm],
      selectionReason: 'Test selection.',
      calibrationState: AiCalibrationState.ready,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced,
      selectedRuntimeExecutor: AiLiteRtExecutorPreference.gpu,
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        aiRuntimeManagerProvider.overrideWithValue(manager),
      ],
    );
    addTearDown(container.dispose);

    expect(
      container.read(aiRuntimeCapabilitiesProvider).supportsImageChat,
      isFalse,
    );

    await repository.recordEvent(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      backendType: AiBackendType.androidLiteRtLm,
      eventType: 'vision_probe_passed',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': aiRuntimeCompatibilityVersion,
        'selectedBackend': AiBackendType.androidLiteRtLm.value,
        'selectedRuntimeExecutor': 'gpu',
        'runtimeProfile': 'standard;litert_executor=gpu',
        'passed': true,
      }),
    );

    container.invalidate(aiRuntimeVisionProbeProvider);
    final probe = await container.read(aiRuntimeVisionProbeProvider.future);

    expect(probe, isNotNull);
    expect(probe!.passed, isTrue);
    expect(
      container.read(aiRuntimeCapabilitiesProvider).supportsImageChat,
      isTrue,
    );
  });

  test(
      'aiRuntimeCapabilitiesProvider keeps note image refine disabled until a matching note probe passes',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = AiRuntimeRepository(db);
    await repository.ensureBundledModelsSeeded();
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.ready,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      installedAt: DateTime(2026, 6, 1, 23),
    );
    await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: AiOrchestrator(),
      managedModelDownloader: _NoopManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': false,
      },
      isAndroidRuntimeOverride: true,
    );
    await repository.upsertSelection(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      selectedBackend: AiBackendType.androidLiteRtLm,
      rankedBackends: const <AiBackendType>[AiBackendType.androidLiteRtLm],
      selectionReason: 'Test selection.',
      calibrationState: AiCalibrationState.ready,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced,
      selectedRuntimeExecutor: AiLiteRtExecutorPreference.gpu,
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        aiRuntimeManagerProvider.overrideWithValue(manager),
      ],
    );
    addTearDown(container.dispose);

    await repository.recordEvent(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      backendType: AiBackendType.androidLiteRtLm,
      eventType: 'vision_probe_passed',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': aiRuntimeCompatibilityVersion,
        'selectedBackend': AiBackendType.androidLiteRtLm.value,
        'selectedRuntimeExecutor': 'gpu',
        'runtimeProfile': 'standard;litert_executor=gpu',
        'passed': true,
      }),
    );

    container.invalidate(aiRuntimeVisionProbeProvider);
    await container.read(aiRuntimeVisionProbeProvider.future);

    expect(
      container.read(aiRuntimeCapabilitiesProvider).supportsImageChat,
      isTrue,
    );
    expect(
      container.read(aiRuntimeCapabilitiesProvider).supportsImageNoteRefine,
      isFalse,
    );

    await repository.recordEvent(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      backendType: AiBackendType.androidLiteRtLm,
      eventType: 'note_vision_probe_passed',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': aiRuntimeCompatibilityVersion,
        'selectedBackend': AiBackendType.androidLiteRtLm.value,
        'selectedRuntimeExecutor': 'gpu',
        'runtimeProfile': 'background_low_impact;litert_executor=cpu',
        'passed': true,
      }),
    );

    container.invalidate(aiRuntimeNoteVisionProbeProvider);
    await container.read(aiRuntimeNoteVisionProbeProvider.future);

    expect(
      container.read(aiRuntimeCapabilitiesProvider).supportsImageNoteRefine,
      isTrue,
    );
  });

  test(
      'aiNoteProcessorProvider stays stable when runtime capability probes update',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = AiRuntimeRepository(db);
    await repository.ensureBundledModelsSeeded();
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.ready,
      installedPath: '/tmp/gemma-4-E2B-it.litertlm',
      installedAt: DateTime(2026, 6, 1, 23),
    );
    await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: AiOrchestrator(),
      managedModelDownloader: _NoopManagedModelDownloader(),
      nativeRuntimeInfoOverride: const <String, Object?>{
        'supportsLiteRtLmRuntime': true,
        'supportsMultimodalSymbols': true,
        'visionProbePassed': false,
      },
      isAndroidRuntimeOverride: true,
    );
    await repository.upsertSelection(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      selectedBackend: AiBackendType.androidLiteRtLm,
      rankedBackends: const <AiBackendType>[AiBackendType.androidLiteRtLm],
      selectionReason: 'Test selection.',
      calibrationState: AiCalibrationState.ready,
      calibrationVersion: aiRuntimeCalibrationVersion,
      performanceMode: AiPerformanceMode.balanced,
      selectedRuntimeExecutor: AiLiteRtExecutorPreference.gpu,
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        aiRuntimeManagerProvider.overrideWithValue(manager),
      ],
    );
    addTearDown(container.dispose);

    final firstProcessor = container.read(aiNoteProcessorProvider);

    await repository.recordEvent(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      backendType: AiBackendType.androidLiteRtLm,
      eventType: 'vision_probe_passed',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': aiRuntimeCompatibilityVersion,
        'selectedBackend': AiBackendType.androidLiteRtLm.value,
        'selectedRuntimeExecutor': 'gpu',
        'runtimeProfile': 'standard;litert_executor=gpu',
        'passed': true,
      }),
    );
    await repository.recordEvent(
      deviceKey: manager.deviceKey,
      modelId: 'gemma-4-e2b-it-litert-lm',
      backendType: AiBackendType.androidLiteRtLm,
      eventType: 'note_vision_probe_passed',
      details: jsonEncode(<String, Object?>{
        'runtimeCompatibilityVersion': aiRuntimeCompatibilityVersion,
        'selectedBackend': AiBackendType.androidLiteRtLm.value,
        'selectedRuntimeExecutor': 'gpu',
        'runtimeProfile': 'background_low_impact;litert_executor=cpu',
        'passed': true,
      }),
    );

    container.invalidate(aiRuntimeVisionProbeProvider);
    container.invalidate(aiRuntimeNoteVisionProbeProvider);
    await container.read(aiRuntimeVisionProbeProvider.future);
    await container.read(aiRuntimeNoteVisionProbeProvider.future);

    expect(
      container.read(aiRuntimeCapabilitiesProvider).supportsImageNoteRefine,
      isTrue,
    );
    expect(container.read(aiNoteProcessorProvider), same(firstProcessor));
  });
}

class _NoopManagedModelDownloader implements AiManagedModelDownloader {
  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) {
    throw UnimplementedError();
  }
}
