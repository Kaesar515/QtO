import 'dart:async';
import 'package:crypto/crypto.dart' as model_test_crypto;
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_runtime_benchmark_case.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_state.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/ai/domain/entities/ai_calibration_trigger.dart';
import 'package:mind_flow/ai/domain/entities/ai_performance_mode.dart';
import 'package:mind_flow/ai/managed_model_artifact_verifier.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const int _tinyTestModelBytes = 4096;

Future<void> _writeTinyTestModelFile(
  File file, {
  int size = _tinyTestModelBytes,
}) async {
  await file.parent.create(recursive: true);
  final writer = await file.open(mode: FileMode.writeOnly);
  try {
    if (size <= 0) {
      await writer.writeFrom(const <int>[1, 2, 3, 4]);
    } else {
      await writer.setPosition(size - 1);
      await writer.writeByte(0);
    }
    await writer.flush();
  } finally {
    await writer.close();
  }
}

Future<void> _seedBundledModelsForTesting(
  AppDatabase db,
  AiRuntimeRepository repository,
) async {
  await repository.ensureBundledModelsSeeded();
  await (db.update(db.aiModelLibrary)
        ..where(
          (t) => t.modelId.isIn(const <String>[
            'gemma-4-e2b-it-q4_k_m',
            'gemma-4-e2b-it-litert-lm',
            'gemma-3-1b-it-litert-lm',
          ]),
        ))
      .write(
    const AiModelLibraryCompanion(
      expectedSizeBytes: Value(_tinyTestModelBytes),
    ),
  );
}

List<AppDiagnosticEventRecord> _runtimeEventsAfter(DateTime baseline) {
  return AppDiagnosticsService.instance
      .recentEvents(scope: 'ai.runtime')
      .where((event) => !event.timestamp.isBefore(baseline))
      .toList(growable: false);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('model download repairs: Base enqueues while Pro finalization is held',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('qto_base_wait_probe_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SyntheticModelRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    repository.preserveFixture = true;
    final staged =
        File('${tempDir.path}/staged/gemma-4-E2B-it.litertlm.download');
    await _writeTinyTestModelFile(staged);
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.verifying,
      downloadTaskId: const Value(null),
      downloadStagingPath: Value(staged.path),
      downloadStatusDetail: const Value('finishing_setup'),
    );
    final entered = Completer<void>();
    final release = Completer<void>();
    final bridge = _FakeAndroidManagedModelDownloadBridge();
    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: _RetryingLocalModelEngine(),
      managedModelDownloader: _ThrowingManagedModelDownloader(),
      modelFileMatcherOverride: (path, _) async {
        if (!File(path).existsSync()) return false;
        if (path.endsWith('.download')) {
          if (!entered.isCompleted) entered.complete();
          await release.future;
        }
        return true;
      },
      androidManagedModelDownloadBridge: bridge,
      nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      isAndroidRuntimeOverride: true,
      autoScheduleStartupMaintenanceOverride: false,
    );
    addTearDown(manager.dispose);
    final recovery = manager.refreshInstalledModelStates();
    await entered.future.timeout(const Duration(seconds: 5));
    var installSettled = false;
    final secondDownload = manager
        .installModel('gemma-3-1b-it-litert-lm', allowMetered: true)
        .whenComplete(() => installSettled = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(bridge.enqueueCalls, 1);
      expect(installSettled, isTrue);
    } finally {
      release.complete();
      await Future.wait([recovery, secondDownload])
          .timeout(const Duration(seconds: 5));
    }
    expect(bridge.enqueueCalls, 1);
    expect(installSettled, isTrue);
  });

  test('model download repairs: concurrent Base requests enqueue once',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('qto_double_admit_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SyntheticModelRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    repository.preserveFixture = true;
    final bridge = _HeldAdmissionBridge();
    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: _RetryingLocalModelEngine(),
      managedModelDownloader: _ThrowingManagedModelDownloader(),
      modelFileMatcherOverride: (path, _) async => File(path).existsSync(),
      androidManagedModelDownloadBridge: bridge,
      nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      isAndroidRuntimeOverride: true,
      autoScheduleStartupMaintenanceOverride: false,
    );
    addTearDown(manager.dispose);
    final first =
        manager.installModel('gemma-3-1b-it-litert-lm', allowMetered: true);
    await bridge.firstEntered.future.timeout(const Duration(seconds: 5));
    final second =
        manager.installModel('gemma-3-1b-it-litert-lm', allowMetered: true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(bridge.enqueueCalls, 1);
    } finally {
      bridge.release.complete();
      await Future.wait([first, second]).timeout(const Duration(seconds: 5));
    }
  });
  test(
      'model download repairs: polling during pending admission preserves one queued task',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('qto_double_admit_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SyntheticModelRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    repository.preserveFixture = true;
    final bridge = _HeldAdmissionBridge();
    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: _RetryingLocalModelEngine(),
      managedModelDownloader: _ThrowingManagedModelDownloader(),
      modelFileMatcherOverride: (path, _) async => File(path).existsSync(),
      androidManagedModelDownloadBridge: bridge,
      nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      isAndroidRuntimeOverride: true,
      autoScheduleStartupMaintenanceOverride: false,
    );
    addTearDown(manager.dispose);
    final first =
        manager.installModel('gemma-3-1b-it-litert-lm', allowMetered: true);
    await bridge.firstEntered.future.timeout(const Duration(seconds: 5));
    final second = manager.refreshInstalledModelStates();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(bridge.enqueueCalls, 1);
      expect(bridge.cancelCalls, 0);
    } finally {
      bridge.release.complete();
      await Future.wait([first, second]).timeout(const Duration(seconds: 5));
      expect(
          (await repository.getModelById('gemma-3-1b-it-litert-lm'))!
              .downloadTaskId,
          41);
      expect(bridge.enqueueCalls, 1);
    }
  });

  test('model download repairs: failed admission releases ownership for retry',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('qto_admission_retry_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SyntheticModelRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    repository.preserveFixture = true;
    final bridge = _HeldAdmissionBridge(failFirst: true);
    final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _ThrowingManagedModelDownloader(),
        modelFileMatcherOverride: (path, _) async => File(path).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
        isAndroidRuntimeOverride: true,
        autoScheduleStartupMaintenanceOverride: false);
    addTearDown(manager.dispose);
    final first = manager.installModel('gemma-3-1b-it-litert-lm');
    await bridge.firstEntered.future.timeout(const Duration(seconds: 5));
    final second = manager.installModel('gemma-3-1b-it-litert-lm');
    final failures = Future.wait([
      expectLater(first, throwsStateError),
      expectLater(second, throwsStateError),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    bridge.release.complete();
    await failures.timeout(const Duration(seconds: 5));
    expect(bridge.enqueueCalls, 1);
    await manager.installModel('gemma-3-1b-it-litert-lm');
    expect(bridge.enqueueCalls, 2);
    expect(
        (await repository.getModelById('gemma-3-1b-it-litert-lm'))!
            .downloadTaskId,
        41);
  });

  for (final fixture
      in <({String name, String? failure, bool outside, bool corrupt})>[
    (
      name: 'gemma3-1b-it-int4.litertlm-3.download',
      failure: null,
      outside: false,
      corrupt: false
    ),
    (
      name: 'gemma3-1b-it-int4.litertlm.download',
      failure: null,
      outside: false,
      corrupt: false
    ),
    (
      name: 'gemma3-1b-it-int4.litertlm-3.download',
      failure: 'path_untrusted',
      outside: true,
      corrupt: false
    ),
    (
      name: 'gemma3-1b-it-int4.litertlm-3.download',
      failure: 'checksum_mismatch',
      outside: false,
      corrupt: true
    ),
    (
      name: 'gemma3-1b-it-int4.litertlm-extra.download',
      failure: 'path_untrusted',
      outside: false,
      corrupt: false
    ),
    (
      name: 'gemma3-1b-it-int4.litertlm-0.download',
      failure: 'path_untrusted',
      outside: false,
      corrupt: false
    ),
    (
      name: 'gemma3-1b-it-int4.litertlm-03.download',
      failure: 'path_untrusted',
      outside: false,
      corrupt: false
    ),
    (
      name: 'gemma-4-E2B-it.litertlm-3.download',
      failure: 'path_untrusted',
      outside: false,
      corrupt: false
    ),
  ]) {
    test(
        'model download repairs: staging ${fixture.name} outside=${fixture.outside} corrupt=${fixture.corrupt}',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('qto_staging_integrity_');
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = _SyntheticModelRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      repository.preserveFixture = true;
      final directory = fixture.outside ? 'outside' : 'models';
      final staged = File('${tempDir.path}/$directory/${fixture.name}');
      await _writeTinyTestModelFile(staged);
      final expectedDigest = model_test_crypto.sha256
          .convert(await staged.readAsBytes())
          .toString();
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-3-1b-it-litert-lm')))
          .write(AiModelLibraryCompanion(
              checksum: Value('sha256:$expectedDigest')));
      if (fixture.corrupt) {
        final bytes = await staged.readAsBytes();
        bytes[0] = 1;
        await staged.writeAsBytes(bytes, flush: true);
      }
      await repository.setModelInstalled(
          modelId: 'gemma-3-1b-it-litert-lm',
          installState: AiModelInstallState.downloading,
          downloadTaskId: const Value(41),
          downloadStagingPath: Value(staged.path),
          downloadedBytes: const Value(_tinyTestModelBytes),
          downloadTotalBytes: const Value(_tinyTestModelBytes));
      final bridge = _FakeAndroidManagedModelDownloadBridge(
          queryResult: AndroidManagedModelDownloadStatus(
              state: AndroidManagedModelDownloadState.successful,
              downloadedBytes: _tinyTestModelBytes,
              totalBytes: _tinyTestModelBytes,
              localPath: staged.path));
      final manager = AiRuntimeManager(
          repository: repository,
          orchestrator: _RetryingLocalModelEngine(),
          managedModelDownloader: _ThrowingManagedModelDownloader(),
          trustAppManagedReadyPlaceholderFilesOverride: false,
          androidManagedModelDownloadBridge: bridge,
          nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
          isAndroidRuntimeOverride: true,
          autoScheduleStartupMaintenanceOverride: false);
      addTearDown(manager.dispose);
      await manager.refreshInstalledModelStates();
      final model = (await repository.getModelById('gemma-3-1b-it-litert-lm'))!;
      final events = await db.select(db.aiRuntimeEvents).get();
      final failures = events
          .where((e) =>
              e.eventType == 'model_download_failed' &&
              e.modelId == model.modelId)
          .toList();
      if (fixture.failure == null) {
        expect(model.installState, AiModelInstallState.ready);
        expect(failures, isEmpty);
        expect(File(model.installedPath!).existsSync(), isTrue);
        expect(
            model_test_crypto.sha256
                .convert(await File(model.installedPath!).readAsBytes())
                .toString(),
            expectedDigest);
      } else {
        expect(model.installState, isNot(AiModelInstallState.ready));
        expect(failures.map((e) => e.failureReason), contains(fixture.failure));
        if (fixture.failure == 'path_untrusted') {
          expect(staged.existsSync(), isTrue);
        }
      }
      expect(bridge.enqueueCalls, fixture.corrupt ? 1 : 0);
    });
  }

  test('restart recovery verifies a completed staging artifact only once',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('qto_restart_digest_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SyntheticModelRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    repository.preserveFixture = true;
    final staged =
        File('${tempDir.path}/models/gemma-4-E2B-it.litertlm.download');
    await _writeTinyTestModelFile(staged);
    final checksum =
        'sha256:${model_test_crypto.sha256.convert(await staged.readAsBytes())}';
    await (db.update(db.aiModelLibrary)
          ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
        .write(AiModelLibraryCompanion(checksum: Value(checksum)));
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.verifying,
      downloadTaskId: const Value(null),
      downloadStagingPath: Value(staged.path),
      downloadStatusDetail: const Value('finishing_setup'),
    );
    final verifier = _CountingRealModelVerifier();
    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: _RetryingLocalModelEngine(),
      managedModelDownloader: _ThrowingManagedModelDownloader(),
      managedModelArtifactVerifier: verifier,
      trustAppManagedReadyPlaceholderFilesOverride: false,
      nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      isAndroidRuntimeOverride: true,
    );
    addTearDown(manager.dispose);
    await manager.refreshInstalledModelStates();
    final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
    expect(model!.installState, AiModelInstallState.ready);
    expect(verifier.stagingHashCount, 1);
  });

  test('initialize and refresh share in-flight staged recovery', () async {
    final tempDir = Directory.systemTemp.createTempSync('qto_recovery_owner_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = AiRuntimeRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    final staged =
        File('${tempDir.path}/staged/gemma-4-E2B-it.litertlm.download');
    await _writeTinyTestModelFile(staged);
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.verifying,
      downloadTaskId: const Value(null),
      downloadStagingPath: Value(staged.path),
      downloadStatusDetail: const Value('finishing_setup'),
    );
    final entered = Completer<void>();
    final release = Completer<void>();
    var recoveryEntrants = 0;
    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: _RetryingLocalModelEngine(),
      managedModelDownloader: _ThrowingManagedModelDownloader(),
      modelFileMatcherOverride: (filePath, expectedSize) async {
        if (!File(filePath).existsSync()) return false;
        if (filePath.endsWith('.download')) {
          recoveryEntrants++;
          if (!entered.isCompleted) entered.complete();
          await release.future;
        }
        return true;
      },
      nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      isAndroidRuntimeOverride: true,
      autoScheduleStartupMaintenanceOverride: false,
    );
    addTearDown(manager.dispose);
    final initialization = manager.initialize();
    await entered.future.timeout(const Duration(seconds: 5));
    final refresh = manager.refreshInstalledModelStates();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(recoveryEntrants, 1);
    } finally {
      release.complete();
      await Future.wait([initialization, refresh]);
    }
    final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
    expect(model!.installState, AiModelInstallState.ready);
  });

  test('finishing failure preserves completed staging and retries locally',
      () async {
    final tempDir =
        Directory.systemTemp.createTempSync('qto_local_install_retry_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SyntheticModelRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    repository.preserveFixture = true;
    final staged =
        File('${tempDir.path}/staged/gemma-4-E2B-it.litertlm.download');
    await _writeTinyTestModelFile(staged);
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.verifying,
      downloadStagingPath: Value(staged.path),
    );
    var failOnce = true;
    final bridge = _FakeAndroidManagedModelDownloadBridge();
    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: _RetryingLocalModelEngine(),
      managedModelDownloader: _ThrowingManagedModelDownloader(),
      androidManagedModelDownloadBridge: bridge,
      modelFileMatcherOverride: (filePath, expectedSize) async {
        if (filePath.endsWith('.download') && failOnce) {
          failOnce = false;
          throw const FileSystemException('Temporary install I/O failure');
        }
        return File(filePath).existsSync();
      },
      nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      isAndroidRuntimeOverride: true,
    );
    addTearDown(manager.dispose);
    await manager.refreshInstalledModelStates();
    expect(
        (await repository.getModelById('gemma-4-e2b-it-litert-lm'))!
            .installState,
        AiModelInstallState.failed);
    expect(staged.existsSync(), isTrue);
    expect(bridge.enqueueCalls, 0);
    await manager.refreshInstalledModelStates();
    expect(
        (await repository.getModelById('gemma-4-e2b-it-litert-lm'))!
            .installState,
        AiModelInstallState.ready);
    expect(bridge.enqueueCalls, 0);
  });

  test('disabled AI can recover a completed model with no download task',
      () async {
    final tempDir =
        Directory.systemTemp.createTempSync('qto_disabled_install_');
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = _SyntheticModelRepository(db);
    await _seedBundledModelsForTesting(db, repository);
    repository.preserveFixture = true;
    final staged =
        File('${tempDir.path}/staged/gemma-4-E2B-it.litertlm.download');
    await _writeTinyTestModelFile(staged);
    await repository.setModelInstalled(
      modelId: 'gemma-4-e2b-it-litert-lm',
      installState: AiModelInstallState.verifying,
      downloadTaskId: const Value(null),
      downloadStagingPath: Value(staged.path),
    );
    final engine = _RetryingLocalModelEngine();
    final manager = AiRuntimeManager(
      repository: repository,
      orchestrator: engine,
      managedModelDownloader: _ThrowingManagedModelDownloader(),
      androidManagedModelDownloadBridge:
          _FakeAndroidManagedModelDownloadBridge(),
      modelFileMatcherOverride: (filePath, expectedSize) async =>
          File(filePath).existsSync(),
      nativeRuntimeInfoOverride: const {'supportsLiteRtLmRuntime': true},
      isAndroidRuntimeOverride: true,
      aiEnabledResolver: () => false,
    );
    addTearDown(manager.dispose);
    await manager.reconcileActiveManagedDownloadsWhileDisabled();
    expect(
        (await repository.getModelById('gemma-4-e2b-it-litert-lm'))!
            .installState,
        AiModelInstallState.ready);
    expect(engine.warmModelCalls, 0);
    expect(engine.processNoteCalls, 0);
  });

  group('AiOrchestrator runtime timeout profile encoding', () {
    test('keeps request and runtime profile timeout aligned for large budgets',
        () {
      final runtimeProfile = buildAiRuntimeProfileWithTimeout(
        baseRuntimeProfile: 'standard;litert_executor=cpu',
        requestTimeout: const Duration(minutes: 5),
      );

      expect(runtimeProfile, contains('litert_timeout_ms=300000'));
      expect(
        encodedAiRuntimeProfileTimeoutMs(const Duration(minutes: 5)),
        300000,
      );
    });

    test('allows the largest modeled note budget in the runtime profile', () {
      final runtimeProfile = buildAiRuntimeProfileWithTimeout(
        baseRuntimeProfile: 'standard;litert_executor=cpu',
        requestTimeout: const Duration(minutes: 8),
      );

      expect(runtimeProfile, contains('litert_timeout_ms=480000'));
      expect(
        encodedAiRuntimeProfileTimeoutMs(const Duration(minutes: 8)),
        480000,
      );
    });

    test('replaces stale timeout segments instead of duplicating them', () {
      final runtimeProfile = buildAiRuntimeProfileWithTimeout(
        baseRuntimeProfile:
            'standard;litert_executor=gpu;litert_timeout_ms=45000',
        requestTimeout: const Duration(minutes: 3),
      );

      expect(
        RegExp('litert_timeout_ms=').allMatches(runtimeProfile),
        hasLength(1),
      );
      expect(runtimeProfile, contains('litert_timeout_ms=180000'));
    });
  });

  group('shouldEnableParallelAiLanes', () {
    test('allows small CPU models without benchmark gating', () {
      final enabled = shouldEnableParallelAiLanes(
        expectedSizeBytes: 500 * 1024 * 1024,
        backendType: AiBackendType.llamaCpu,
      );

      expect(enabled, isTrue);
    });

    test('allows small Vulkan models to keep an isolated background lane', () {
      final enabled = shouldEnableParallelAiLanes(
        expectedSizeBytes: 500 * 1024 * 1024,
        backendType: AiBackendType.llamaVulkan,
      );

      expect(enabled, isTrue);
    });

    test(
        'allows benchmark-proven Vulkan models to keep an isolated background lane',
        () {
      final enabled = shouldEnableParallelAiLanes(
        expectedSizeBytes: 1300 * 1024 * 1024,
        backendType: AiBackendType.llamaVulkan,
        measuredFirstTokenMs: 820,
        measuredDecodeMsPerToken: 41,
        measuredMemoryMb: 2400,
      );

      expect(enabled, isTrue);
    });

    test('allows stronger devices to keep heavier global models in parallel',
        () {
      final enabled = shouldEnableParallelAiLanes(
        expectedSizeBytes: 1300 * 1024 * 1024,
        backendType: AiBackendType.llamaCpu,
        measuredFirstTokenMs: 820,
        measuredDecodeMsPerToken: 41,
        measuredMemoryMb: 2400,
      );

      expect(enabled, isTrue);
    });

    test('keeps heavier models single-lane on weaker benchmark results', () {
      final enabled = shouldEnableParallelAiLanes(
        expectedSizeBytes: 1300 * 1024 * 1024,
        backendType: AiBackendType.llamaCpu,
        measuredFirstTokenMs: 1800,
        measuredDecodeMsPerToken: 88,
        measuredMemoryMb: 3900,
      );

      expect(enabled, isFalse);
    });
  });

  group('detectAndroidGpuFamilyFromProbe', () {
    test('detects Adreno from Qualcomm Vulkan metadata', () {
      final family = detectAndroidGpuFamilyFromProbe(<String, dynamic>{
        'deviceNames': <String>['Vulkan0'],
        'deviceDescriptions': <String>[
          'Adreno (TM) 750 | Qualcomm proprietary driver',
        ],
        'deviceRegistries': <String>['Vulkan0'],
      });

      expect(family, AiAndroidGpuFamily.adreno);
    });

    test('detects Samsung Xclipse from probe metadata', () {
      final family = detectAndroidGpuFamilyFromProbe(<String, dynamic>{
        'deviceDescriptions': <String>['Samsung Xclipse 940'],
      });

      expect(family, AiAndroidGpuFamily.xclipse);
    });

    test('detects Mali and Immortalis as ARM-family GPUs', () {
      expect(
        detectAndroidGpuFamilyFromProbe(<String, dynamic>{
          'deviceDescriptions': <String>['ARM Mali-G720'],
        }),
        AiAndroidGpuFamily.mali,
      );
      expect(
        detectAndroidGpuFamilyFromProbe(<String, dynamic>{
          'deviceDescriptions': <String>['Immortalis-G720'],
        }),
        AiAndroidGpuFamily.mali,
      );
    });

    test('detects Adreno from an unavailable Vulkan reason string', () {
      final family = detectAndroidGpuFamilyFromProbe(<String, dynamic>{
        'reason':
            'Android reports Vulkan 1.1.128 on Adreno (TM) 640, but the current llama.cpp Android Vulkan runtime requires Vulkan 1.2 or newer.',
      });

      expect(family, AiAndroidGpuFamily.adreno);
    });
  });

  group('cpuFallbackSelectionReasonFromFailures', () {
    test('keeps the generic message when no accelerator reason exists', () {
      expect(
        cpuFallbackSelectionReasonFromFailures(const <AiBackendType, String?>{
          AiBackendType.llamaCpu: null,
        }),
        'CPU fallback stays active because no accelerator is ready yet.',
      );
    });

    test('surfaces concrete accelerator failures when CPU is the only route',
        () {
      final reason = cpuFallbackSelectionReasonFromFailures(
        const <AiBackendType, String?>{
          AiBackendType.llamaVulkan:
              'Android reports Vulkan 1.1.128 on Adreno (TM) 640, but the current llama.cpp Android Vulkan runtime requires Vulkan 1.2 or newer.',
          AiBackendType.androidQnnNpu:
              'No Qualcomm Hexagon / HTP device is available for this build on this phone.',
        },
      );

      expect(
        reason,
        contains(
          'GPU (Vulkan): Android reports Vulkan 1.1.128 on Adreno (TM) 640',
        ),
      );
      expect(
        reason,
        contains(
          'NPU (QNN): No Qualcomm Hexagon / HTP device is available for this build on this phone.',
        ),
      );
    });
  });

  group('backendProbeFailureReason', () {
    test('prefers native reason text over generic state text', () {
      expect(
        backendProbeFailureReason(
          backendType: AiBackendType.llamaVulkan,
          probe: const <String, dynamic>{
            'available': false,
            'compatible': false,
            'reason':
                'This phone exposes Vulkan 1.1, but the runtime requires Vulkan 1.2 or newer.',
          },
        ),
        contains('Vulkan 1.1'),
      );
    });

    test('uses native error text when reason is absent', () {
      expect(
        backendProbeFailureReason(
          backendType: AiBackendType.androidQnnNpu,
          probe: const <String, dynamic>{
            'available': false,
            'compatible': false,
            'error': 'QNN backend library was not found.',
          },
        ),
        'QNN backend library was not found.',
      );
    });

    test('builds a concrete state reason instead of Backend probe failed', () {
      final reason = backendProbeFailureReason(
        backendType: AiBackendType.llamaVulkan,
        probe: const <String, dynamic>{
          'available': false,
          'compatible': false,
          'success': false,
        },
      );

      expect(
          reason, contains('GPU (Vulkan) probe returned no concrete reason'));
      expect(reason, contains('available=false'));
      expect(reason, isNot(contains('Backend probe failed')));
    });
  });

  group('backgroundNoteBackendForSelection', () {
    test('keeps Gemma Android Vulkan notes on Vulkan when BF16 shaders exist',
        () {
      expect(
        backgroundNoteBackendForSelection(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          selectedBackend: AiBackendType.llamaVulkan,
          isAndroidPlatform: true,
          androidVulkanBf16ShadersEnabled: true,
        ),
        AiBackendType.llamaVulkan,
      );
    });

    test('keeps non-Android Gemma background notes on the selected backend',
        () {
      expect(
        backgroundNoteBackendForSelection(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          selectedBackend: AiBackendType.llamaVulkan,
          isAndroidPlatform: false,
        ),
        AiBackendType.llamaVulkan,
      );
    });

    test('keeps CPU background notes on CPU', () {
      expect(
        backgroundNoteBackendForSelection(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          selectedBackend: AiBackendType.llamaCpu,
          isAndroidPlatform: true,
        ),
        AiBackendType.llamaCpu,
      );
    });

    test('falls back to CPU when Gemma Vulkan BF16 shaders are missing', () {
      expect(
        backgroundNoteBackendForSelection(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          selectedBackend: AiBackendType.llamaVulkan,
          isAndroidPlatform: true,
          androidVulkanBf16ShadersEnabled: false,
        ),
        AiBackendType.llamaCpu,
      );
    });
  });

  group('rankedNoteBackendsForSelection', () {
    test('keeps distinct note routes in ranked order', () {
      expect(
        rankedNoteBackendsForSelection(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          rankedBackends: const <AiBackendType>[
            AiBackendType.llamaVulkan,
            AiBackendType.llamaCpu,
          ],
          isAndroidPlatform: true,
          androidVulkanBf16ShadersEnabled: true,
        ),
        const <AiBackendType>[
          AiBackendType.llamaVulkan,
          AiBackendType.llamaCpu,
        ],
      );
    });

    test('deduplicates Gemma Android note routes when Vulkan is BF16-blocked',
        () {
      expect(
        rankedNoteBackendsForSelection(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          rankedBackends: const <AiBackendType>[
            AiBackendType.llamaVulkan,
            AiBackendType.llamaCpu,
          ],
          isAndroidPlatform: true,
          androidVulkanBf16ShadersEnabled: false,
        ),
        const <AiBackendType>[AiBackendType.llamaCpu],
      );
    });
  });

  group('noteRouteFallbackBackendForFailure', () {
    test('moves a failing Vulkan note route to CPU when CPU is available', () {
      expect(
        noteRouteFallbackBackendForFailure(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          failingBackend: AiBackendType.llamaVulkan,
          rankedBackends: const <AiBackendType>[
            AiBackendType.llamaVulkan,
            AiBackendType.llamaCpu,
          ],
          isAndroidPlatform: true,
          androidVulkanBf16ShadersEnabled: true,
        ),
        AiBackendType.llamaCpu,
      );
    });

    test('does not promote a failing CPU note route to Vulkan automatically',
        () {
      expect(
        noteRouteFallbackBackendForFailure(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          failingBackend: AiBackendType.llamaCpu,
          rankedBackends: const <AiBackendType>[
            AiBackendType.llamaCpu,
            AiBackendType.llamaVulkan,
          ],
          isAndroidPlatform: true,
          androidVulkanBf16ShadersEnabled: true,
        ),
        AiBackendType.llamaCpu,
      );
    });

    test('does not try to revive BF16-blocked Vulkan as a note fallback', () {
      expect(
        noteRouteFallbackBackendForFailure(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          failingBackend: AiBackendType.llamaCpu,
          rankedBackends: const <AiBackendType>[
            AiBackendType.llamaVulkan,
            AiBackendType.llamaCpu,
          ],
          isAndroidPlatform: true,
          androidVulkanBf16ShadersEnabled: false,
        ),
        AiBackendType.llamaCpu,
      );
    });
  });

  group('aiNoteFailureCountsAsRuntimeFailure', () {
    test('treats timeout and cancelled note failures as runtime issues', () {
      expect(
        aiNoteFailureCountsAsRuntimeFailure(
          AiProcessResult.failure(
            stage: 'timeout',
            error: 'AI note processing reached the note time budget.',
          ),
        ),
        isTrue,
      );
      expect(
        aiNoteFailureCountsAsRuntimeFailure(
          AiProcessResult.failure(
            stage: 'cancelled',
            error: 'Inference cancelled.',
          ),
        ),
        isTrue,
      );
    });

    test('treats process-note bridge failures as note runtime issues', () {
      expect(
        aiNoteFailureCountsAsRuntimeFailure(
          AiProcessResult.failure(
            stage: 'process_note',
            error: 'Failed to decode prompt',
          ),
        ),
        isTrue,
      );
    });

    test('keeps plain parse failures out of note runtime accounting', () {
      expect(
        aiNoteFailureCountsAsRuntimeFailure(
          AiProcessResult.failure(
            stage: 'parse',
            error: 'AI returned invalid JSON.',
          ),
        ),
        isFalse,
      );
    });

    test(
        'treats completed note results with no usable output as runtime issues',
        () {
      expect(
        aiNoteFailureCountsAsRuntimeFailure(
          AiProcessResult.fromActionExtractionResponse(
            '{"stage":"completed","suggestions":[]}',
          ),
        ),
        isTrue,
      );
    });
  });

  group('aiNoteRuntimeFailureCountIsDegraded', () {
    test('marks the route unhealthy after the second note runtime failure', () {
      expect(aiNoteRuntimeFailureCountIsDegraded(1), isFalse);
      expect(aiNoteRuntimeFailureCountIsDegraded(2), isTrue);
      expect(aiNoteRuntimeFailureCountIsDegraded(3), isTrue);
    });
  });

  group('nativeAndroidVulkanBf16ShadersEnabled', () {
    test('reads bool and string runtime flags', () {
      expect(
        nativeAndroidVulkanBf16ShadersEnabled(
          <String, Object?>{'androidVulkanBf16ShadersEnabled': true},
        ),
        isTrue,
      );
      expect(
        nativeAndroidVulkanBf16ShadersEnabled(
          <String, Object?>{'androidVulkanBf16ShadersEnabled': 'true'},
        ),
        isTrue,
      );
      expect(
        nativeAndroidVulkanBf16ShadersEnabled(
          <String, Object?>{'androidVulkanBf16ShadersEnabled': false},
        ),
        isFalse,
      );
    });
  });

  group('shouldForceSingleLaneGemmaRuntime', () {
    test('keeps Android Gemma runtimes single-lane', () {
      expect(
        shouldForceSingleLaneGemmaRuntime(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          isAndroidPlatform: true,
        ),
        isTrue,
      );
      expect(
        shouldForceSingleLaneGemmaRuntime(
          modelId: 'gemma-3-1b-it-litert-lm',
          isAndroidPlatform: true,
        ),
        isTrue,
      );
    });

    test('does not force single-lane for non-Android or other models', () {
      expect(
        shouldForceSingleLaneGemmaRuntime(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          isAndroidPlatform: false,
        ),
        isFalse,
      );
      expect(
        shouldForceSingleLaneGemmaRuntime(
          modelId: 'tinyllama',
          isAndroidPlatform: true,
        ),
        isFalse,
      );
    });
  });

  group('effectiveSelectedBackendForCurrentRuntime', () {
    test('ignores stale accelerator selections without current rows', () {
      final selection = _runtimeSelection(
        selectedBackend: AiBackendType.llamaVulkan,
      ).copyWith(calibrationVersion: 'old-runtime');

      expect(
        effectiveSelectedBackendForCurrentRuntime(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          selection: selection,
          currentProfileCount: 0,
          nativeRuntimeInfo: const <String, Object?>{
            'androidVulkanBf16ShadersEnabled': true,
          },
          isAndroidPlatform: true,
        ),
        AiBackendType.llamaCpu,
      );
    });

    test('keeps current Vulkan selections when BF16 shaders are available', () {
      expect(
        effectiveSelectedBackendForCurrentRuntime(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          selection: _runtimeSelection(
            selectedBackend: AiBackendType.llamaVulkan,
          ),
          currentProfileCount: 1,
          nativeRuntimeInfo: const <String, Object?>{
            'androidVulkanBf16ShadersEnabled': true,
          },
          isAndroidPlatform: true,
        ),
        AiBackendType.llamaVulkan,
      );
    });

    test('forces CPU when Gemma Vulkan lacks BF16 shader support', () {
      expect(
        effectiveSelectedBackendForCurrentRuntime(
          modelId: 'gemma-4-e2b-it-q4_k_m',
          selection: _runtimeSelection(
            selectedBackend: AiBackendType.llamaVulkan,
          ),
          currentProfileCount: 1,
          nativeRuntimeInfo: const <String, Object?>{
            'androidVulkanBf16ShadersEnabled': false,
          },
          isAndroidPlatform: true,
        ),
        AiBackendType.llamaCpu,
      );
    });
  });

  group('benchmark timing payload selection', () {
    test('prefers note-like timing cases ahead of chat timing', () {
      final tiny = <String, dynamic>{
        'success': true,
        'generatedTokens': 0,
        'totalMs': 600,
      };
      final passive = <String, dynamic>{
        'success': true,
        'generatedTokens': 22,
        'firstTokenMs': 210,
        'decodeMsPerToken': 44.1,
        'totalMs': 1800,
      };
      final actionable = <String, dynamic>{
        'success': true,
        'generatedTokens': 28,
        'firstTokenMs': 190,
        'decodeMsPerToken': 41.2,
        'totalMs': 2100,
      };
      final chat = <String, dynamic>{
        'success': true,
        'generatedTokens': 12,
        'firstTokenMs': 120,
        'decodeMsPerToken': 18.5,
        'totalMs': 620,
      };
      final action = <String, dynamic>{
        'success': true,
        'generatedTokens': 40,
        'firstTokenMs': 123,
        'decodeMsPerToken': 121.95,
        'totalMs': 7987,
      };
      final ocr = <String, dynamic>{
        'success': true,
        'generatedTokens': 40,
        'firstTokenMs': 126,
        'decodeMsPerToken': 124.65,
        'totalMs': 7703,
      };

      expect(
        selectBenchmarkTimingPayloadForProfile(
          tinyRefineResult: tiny,
          passiveRefineResult: passive,
          actionableRefineResult: actionable,
          chatFirstTokenResult: chat,
          actionExtractResult: action,
          ocrActionExtractResult: ocr,
        ),
        same(action),
      );
      expect(
        benchmarkTimingPayloadSourceForProfile(
          tinyRefineResult: tiny,
          passiveRefineResult: passive,
          actionableRefineResult: actionable,
          chatFirstTokenResult: chat,
          actionExtractResult: action,
          ocrActionExtractResult: ocr,
        ),
        'action_extract',
      );
    });

    test('falls back to chat timing only when note-like cases are unusable',
        () {
      final tiny = <String, dynamic>{'success': true, 'generatedTokens': 0};
      final passive = <String, dynamic>{'success': true, 'generatedTokens': 0};
      final actionable = <String, dynamic>{
        'success': true,
        'generatedTokens': 0,
      };
      final chat = <String, dynamic>{
        'success': true,
        'generatedTokens': 8,
        'firstTokenMs': 115,
        'decodeMsPerToken': 16.4,
      };
      final action = <String, dynamic>{'success': true, 'generatedTokens': 0};
      final ocr = <String, dynamic>{'success': true, 'generatedTokens': 0};

      expect(
        selectBenchmarkTimingPayloadForProfile(
          tinyRefineResult: tiny,
          passiveRefineResult: passive,
          actionableRefineResult: actionable,
          chatFirstTokenResult: chat,
          actionExtractResult: action,
          ocrActionExtractResult: ocr,
        ),
        same(chat),
      );
      expect(
        benchmarkTimingPayloadSourceForProfile(
          tinyRefineResult: tiny,
          passiveRefineResult: passive,
          actionableRefineResult: actionable,
          chatFirstTokenResult: chat,
          actionExtractResult: action,
          ocrActionExtractResult: ocr,
        ),
        'chat_first_token',
      );
    });

    test('treats all zero-token benchmark cases as invalid timing', () {
      final tiny = <String, dynamic>{'success': true, 'generatedTokens': 0};
      final passive = <String, dynamic>{'success': true, 'generatedTokens': 0};
      final actionable = <String, dynamic>{
        'success': true,
        'generatedTokens': 0
      };
      final chat = <String, dynamic>{'success': true, 'generatedTokens': 0};
      final action = <String, dynamic>{'success': true, 'generatedTokens': 0};
      final ocr = <String, dynamic>{'success': true, 'generatedTokens': 0};

      expect(
        selectBenchmarkTimingPayloadForProfile(
          tinyRefineResult: tiny,
          passiveRefineResult: passive,
          actionableRefineResult: actionable,
          chatFirstTokenResult: chat,
          actionExtractResult: action,
          ocrActionExtractResult: ocr,
        ),
        isNull,
      );
      expect(benchmarkHasGeneratedTokens(chat), isFalse);
    });

    test('accepts proxy timing payloads when total timing exists', () {
      final proxy = <String, dynamic>{
        'success': true,
        'generatedTokens': 0,
        'totalMs': 920,
        'promptMs': 920,
      };

      expect(benchmarkHasGeneratedTokens(proxy), isFalse);
      expect(benchmarkHasUsableTiming(proxy), isTrue);
    });
  });

  group('AiRuntimeBenchmarkPlan', () {
    test('uses the quick core benchmark plan for very large models', () {
      final plan = buildAiRuntimeBenchmarkPlan(
        expectedModelSizeBytes: 4 * 1024 * 1024 * 1024,
      );

      expect(plan.scope, AiRuntimeBenchmarkScope.quick);
      expect(plan.kind, AiRuntimeBenchmarkPlanKind.core);
      expect(
        plan.includedCaseIds,
        const <String>[
          'actionable_refine',
          'chat_first_token',
          'action_extract',
        ],
      );
      expect(
        plan.skippedCaseIds,
        const <String>[
          'tiny_refine',
          'passive_refine',
          'ocr_action_extract',
        ],
      );
    });

    test('keeps the quick full benchmark plan below the very large threshold',
        () {
      final plan = buildAiRuntimeBenchmarkPlan(
        expectedModelSizeBytes: 2 * 1024 * 1024 * 1024,
      );

      expect(plan.scope, AiRuntimeBenchmarkScope.quick);
      expect(plan.kind, AiRuntimeBenchmarkPlanKind.full);
      expect(plan.caseCount, 5);
      expect(plan.skippedCaseIds, const <String>['ocr_action_extract']);
    });

    test('uses the deep benchmark plan even for very large models', () {
      final plan = buildAiRuntimeBenchmarkPlan(
        expectedModelSizeBytes: 4 * 1024 * 1024 * 1024,
        scope: AiRuntimeBenchmarkScope.deep,
      );

      expect(plan.scope, AiRuntimeBenchmarkScope.deep);
      expect(plan.kind, AiRuntimeBenchmarkPlanKind.full);
      expect(plan.caseCount, 6);
      expect(plan.skippedCaseIds, isEmpty);
    });

    test('treats skipped benchmark payloads as skipped, not failed timing', () {
      final payload = buildSkippedBenchmarkPayload(
        benchmarkCase: const AiRuntimeBenchmarkCase(
          id: 'tiny_refine',
          operationMode: 'refine_only_note',
          prompt: '{"operation_mode":"refine_only_note"}',
          maxGenTokens: 16,
        ),
        reason:
            'Skipped in the quick speed benchmark plan for very large models.',
      );

      expect(payload['success'], isTrue);
      expect(payload['skipped'], isTrue);
      expect(benchmarkHasGeneratedTokens(payload), isFalse);
    });

    test(
        'quick benchmark can stop early when a backend cannot beat the incumbent',
        () {
      expect(
        shouldStopQuickBenchmarkEarly(
          benchmarkScope: AiRuntimeBenchmarkScope.quick,
          performanceMode: AiPerformanceMode.balanced,
          incumbentScore: 500,
          loadMs: 2200,
          firstTokenMs: 1450,
          decodeMsPerToken: 72,
          memoryMb: 2600,
        ),
        isTrue,
      );
    });

    test('deep benchmark never uses the quick early-stop shortcut', () {
      expect(
        shouldStopQuickBenchmarkEarly(
          benchmarkScope: AiRuntimeBenchmarkScope.deep,
          performanceMode: AiPerformanceMode.balanced,
          incumbentScore: 820,
          loadMs: 2200,
          firstTokenMs: 1450,
          decodeMsPerToken: 72,
          memoryMb: 2600,
        ),
        isFalse,
      );
    });

    test('labels and decodes benchmark scopes clearly', () {
      expect(
        benchmarkScopeLabel(AiRuntimeBenchmarkScope.quick),
        'Quick benchmark',
      );
      expect(
        benchmarkScopeLabel(AiRuntimeBenchmarkScope.deep),
        'Deep benchmark',
      );
      expect(
        decodeBenchmarkScope('deep'),
        AiRuntimeBenchmarkScope.deep,
      );
      expect(
        decodeBenchmarkScope('unexpected'),
        AiRuntimeBenchmarkScope.quick,
      );
    });
  });

  group('runtimeProfileSelectionTier', () {
    test('lets benchmarked CPU and GPU compete in the same score tier', () {
      expect(
        runtimeProfileSelectionTier(
          backendType: AiBackendType.llamaCpu,
          successful: true,
        ),
        runtimeProfileSelectionTier(
          backendType: AiBackendType.llamaVulkan,
          successful: true,
        ),
      );
    });

    test('keeps compatibility-only accelerators below measured profiles', () {
      expect(
        runtimeProfileSelectionTier(
          backendType: AiBackendType.llamaCpu,
          successful: true,
        ),
        lessThan(
          runtimeProfileSelectionTier(
            backendType: AiBackendType.llamaVulkan,
            successful: false,
          ),
        ),
      );
    });
  });

  group('buildAiBenchmarkSummary', () {
    test('explains when no profile rows exist yet', () {
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(selectedBackend: AiBackendType.llamaCpu),
        profiles: const <AiRuntimeProfileRecord>[],
        allProfiles: const <AiRuntimeProfileRecord>[],
        osVersion: 'android-test',
      );

      expect(summary.selectedTimingStatus, 'No current row');
      expect(summary.visibleProfileRows, 0);
      expect(summary.missingRowReason, contains('CPU'));
    });

    test('separates compatibility-only rows from timed benchmarks', () {
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(
          selectedBackend: AiBackendType.llamaVulkan,
        ),
        profiles: <AiRuntimeProfileRecord>[
          _runtimeProfile(
            backend: AiBackendType.llamaVulkan,
            available: true,
            compatible: true,
          ),
        ],
        allProfiles: <AiRuntimeProfileRecord>[
          _runtimeProfile(
            backend: AiBackendType.llamaVulkan,
            available: true,
            compatible: true,
          ),
        ],
        osVersion: 'android-test',
      );

      expect(summary.benchmarkWinner, isNull);
      expect(summary.selectedTimingStatus, 'Compatible, not timed');
      expect(summary.selectedCompatibleWithoutBenchmark, isTrue);
      expect(
        summary.compatibleWithoutBenchmarkBackends,
        contains(AiBackendType.llamaVulkan),
      );
    });

    test('counts stale runtime rows separately from visible rows', () {
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(
          selectedBackend: AiBackendType.llamaCpu,
          lastBenchAt: DateTime(2026, 4, 18, 12),
        ),
        profiles: const <AiRuntimeProfileRecord>[],
        allProfiles: <AiRuntimeProfileRecord>[
          _runtimeProfile(
            backend: AiBackendType.llamaCpu,
            appRuntimeVersion: 'old-runtime',
          ),
        ],
        osVersion: 'android-test',
      );

      expect(summary.visibleProfileRows, 0);
      expect(summary.totalProfileRows, 1);
      expect(summary.staleProfileRows, 1);
      expect(summary.missingRowReason, contains('Older rows are hidden'));
    });

    test('allows CPU to be winner while GPU is only compatible', () {
      final cpu = _runtimeProfile(
        backend: AiBackendType.llamaCpu,
        successful: true,
        loadMs: 50,
        promptMs: 1000,
        firstTokenMs: 400,
        decodeMsPerToken: 20,
        realisticCaseMs: 1800,
        score: 10,
      );
      final gpu = _runtimeProfile(
        backend: AiBackendType.llamaVulkan,
        available: true,
        compatible: true,
      );
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(selectedBackend: AiBackendType.llamaCpu),
        profiles: <AiRuntimeProfileRecord>[cpu, gpu],
        allProfiles: <AiRuntimeProfileRecord>[cpu, gpu],
        osVersion: 'android-test',
      );

      expect(summary.benchmarkWinnerBackend, AiBackendType.llamaCpu);
      expect(summary.selectedTimingStatus, 'Measured');
      expect(
        summary.compatibleWithoutBenchmarkBackends,
        contains(AiBackendType.llamaVulkan),
      );
    });

    test('marks selected backend with failed timing as measured failed', () {
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(selectedBackend: AiBackendType.llamaCpu),
        profiles: <AiRuntimeProfileRecord>[
          _runtimeProfile(
            backend: AiBackendType.llamaCpu,
            available: true,
            compatible: true,
            successful: false,
            loadMs: 60,
            promptMs: 1200,
            failureReason: 'Benchmark generated no usable output.',
          ),
        ],
        allProfiles: <AiRuntimeProfileRecord>[
          _runtimeProfile(
            backend: AiBackendType.llamaCpu,
            available: true,
            compatible: true,
            successful: false,
            loadMs: 60,
            promptMs: 1200,
            failureReason: 'Benchmark generated no usable output.',
          ),
        ],
        osVersion: 'android-test',
      );

      expect(summary.selectedTimingStatus, 'Measured, failed');
      expect(summary.selectedHasSuccessfulBenchmark, isFalse);
      expect(summary.missingRowReason, contains('no successful speed result'));
    });

    test('marks selected backend with incomplete timing as measured proxy', () {
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(selectedBackend: AiBackendType.llamaCpu),
        profiles: <AiRuntimeProfileRecord>[
          _runtimeProfile(
            backend: AiBackendType.llamaCpu,
            available: true,
            compatible: true,
            successful: false,
            loadMs: 60,
            promptMs: 920,
            realisticCaseMs: 920,
            failureReason:
                'Benchmark finished without usable timing tokens for the LiteRT quick chat case.',
          ),
        ],
        allProfiles: <AiRuntimeProfileRecord>[
          _runtimeProfile(
            backend: AiBackendType.llamaCpu,
            available: true,
            compatible: true,
            successful: false,
            loadMs: 60,
            promptMs: 920,
            realisticCaseMs: 920,
            failureReason:
                'Benchmark finished without usable timing tokens for the LiteRT quick chat case.',
          ),
        ],
        osVersion: 'android-test',
      );

      expect(summary.selectedTimingStatus, 'Measured, proxy timing');
      expect(summary.selectedHasSuccessfulBenchmark, isFalse);
    });

    test(
        'does not certify a benchmark winner when all timing rows are proxy-only',
        () {
      final cpu = _runtimeProfile(
        backend: AiBackendType.androidLiteRtLm,
        runtimeExecutor: 'cpu',
        requestedRuntimeExecutor: 'cpu',
        actualRuntimeExecutor: 'cpu',
        successful: true,
        promptMs: 1570,
        realisticCaseMs: 1570,
        score: 1570,
        failureReason:
            '[proxy-timing]LiteRT quick chat finished without generated token telemetry. Timing is approximate.',
      );
      final gpu = _runtimeProfile(
        backend: AiBackendType.androidLiteRtLm,
        runtimeExecutor: 'gpu',
        requestedRuntimeExecutor: 'gpu',
        actualRuntimeExecutor: 'gpu',
        successful: true,
        promptMs: 486,
        realisticCaseMs: 486,
        score: 486,
        failureReason:
            '[proxy-timing]LiteRT quick chat finished without generated token telemetry. Timing is approximate.',
      );
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(
          selectedBackend: AiBackendType.androidLiteRtLm,
          selectedRuntimeExecutor: AiLiteRtExecutorPreference.cpu,
        ),
        profiles: <AiRuntimeProfileRecord>[cpu, gpu],
        allProfiles: <AiRuntimeProfileRecord>[cpu, gpu],
        osVersion: 'android-test',
      );

      expect(summary.benchmarkWinner, isNull);
      expect(summary.benchmarkWinnerBackend, isNull);
    });

    test(
        'selects the matching LiteRT executor row when one backend has CPU and GPU benchmark rows',
        () {
      final cpu = _runtimeProfile(
        backend: AiBackendType.androidLiteRtLm,
        runtimeExecutor: 'cpu',
        requestedRuntimeExecutor: 'cpu',
        actualRuntimeExecutor: 'cpu',
        successful: true,
        loadMs: 110,
        promptMs: 1900,
        firstTokenMs: 700,
        decodeMsPerToken: 31,
        score: 18,
      );
      final gpu = _runtimeProfile(
        backend: AiBackendType.androidLiteRtLm,
        runtimeExecutor: 'gpu',
        requestedRuntimeExecutor: 'gpu',
        actualRuntimeExecutor: 'gpu',
        successful: true,
        loadMs: 90,
        promptMs: 1100,
        firstTokenMs: 420,
        decodeMsPerToken: 15,
        score: 10,
      );
      final summary = buildAiBenchmarkSummary(
        selection: _runtimeSelection(
          selectedBackend: AiBackendType.androidLiteRtLm,
          selectedRuntimeExecutor: AiLiteRtExecutorPreference.cpu,
        ),
        profiles: <AiRuntimeProfileRecord>[cpu, gpu],
        allProfiles: <AiRuntimeProfileRecord>[cpu, gpu],
        osVersion: 'android-test',
      );

      expect(summary.selectedProfile, isNotNull);
      expect(summary.selectedProfile!.runtimeExecutor, 'cpu');
      expect(summary.benchmarkWinner, isNotNull);
      expect(summary.benchmarkWinner!.runtimeExecutor, 'gpu');
    });
  });

  group('gemma4AndroidVulkanFamilyBlockReason', () {
    const modelId = 'gemma-4-e2b-it-q4_k_m';

    test('allows validated Adreno Vulkan devices', () {
      final reason = gemma4AndroidVulkanFamilyBlockReason(
        modelId: modelId,
        isAndroidPlatform: true,
        backendType: AiBackendType.llamaVulkan,
        probe: <String, dynamic>{
          'deviceDescriptions': <String>['Adreno (TM) 750'],
        },
      );

      expect(reason, isNull);
    });

    test('allows Samsung Xclipse Vulkan devices into guarded routing', () {
      final reason = gemma4AndroidVulkanFamilyBlockReason(
        modelId: modelId,
        isAndroidPlatform: true,
        backendType: AiBackendType.llamaVulkan,
        probe: <String, dynamic>{
          'deviceDescriptions': <String>['Samsung Xclipse 940'],
        },
      );

      expect(reason, isNull);
    });

    test('keeps unknown Vulkan families on CPU until experimental mode', () {
      final reason = gemma4AndroidVulkanFamilyBlockReason(
        modelId: modelId,
        isAndroidPlatform: true,
        backendType: AiBackendType.llamaVulkan,
        probe: <String, dynamic>{
          'deviceDescriptions': <String>['Vulkan GPU Family 99'],
        },
      );

      expect(reason, isNotNull);
      expect(reason, contains('unified device benchmark path'));
    });
  });

  group('isGemmaExperimentalVulkanBlockedReason', () {
    test('matches the known family-gating messages', () {
      expect(
        isGemmaExperimentalVulkanBlockedReason(
          'Gemma 4 GPU mode stays on CPU for unrecognized Android GPU families until that GPU family is validated for the unified device benchmark path.',
        ),
        isTrue,
      );
      expect(
        isGemmaExperimentalVulkanBlockedReason(
          'Gemma 4 Vulkan was turned off on this device after the previous risky GPU session did not finish cleanly.',
        ),
        isTrue,
      );
      expect(
        isGemmaExperimentalVulkanBlockedReason(
          'Experimental Gemma GPU was turned off after the previous risky Vulkan session did not finish cleanly on this device.',
        ),
        isTrue,
      );
    });

    test('ignores unrelated runtime failure messages', () {
      expect(
        isGemmaExperimentalVulkanBlockedReason(
          'Gemma 4 is temporarily limited to CPU because Android NPU inference is not validated in the current runtime.',
        ),
        isFalse,
      );
      expect(isGemmaExperimentalVulkanBlockedReason(null), isFalse);
      expect(isGemmaExperimentalVulkanBlockedReason(''), isFalse);
    });
  });

  group('resetRiskyBackendRecoveryState', () {
    test('clears saved risky backend markers but preserves other flags', () {
      final cleared = resetRiskyBackendRecoveryState(<String, dynamic>{
        'allowExperimentalGemmaVulkan': true,
        'autoDisabledRiskyBackends': <String>['llama_vulkan'],
        'pendingBackend': 'llama_vulkan',
        'pendingStartedAt': '2026-04-13T10:00:00.000Z',
      }, updatedAt: '2026-04-13T12:00:00.000Z');

      expect(cleared['allowExperimentalGemmaVulkan'], isTrue);
      expect(cleared.containsKey('autoDisabledRiskyBackends'), isFalse);
      expect(cleared.containsKey('pendingBackend'), isFalse);
      expect(cleared.containsKey('pendingStartedAt'), isFalse);
      expect(cleared['updatedAt'], '2026-04-13T12:00:00.000Z');
    });
  });

  group('isBackendUsableFromCompatibilityCheck', () {
    test(
        'allows Gemma Android Vulkan after a successful compatibility probe even before benchmark timing exists',
        () {
      final usable = isBackendUsableFromCompatibilityCheck(
        modelId: 'gemma-4-e2b-it-q4_k_m',
        isAndroidPlatform: true,
        backendType: AiBackendType.llamaVulkan,
        available: true,
        compatible: true,
        successful: false,
      );

      expect(usable, isTrue);
    });

    test('keeps unrelated accelerators benchmark-gated', () {
      final usable = isBackendUsableFromCompatibilityCheck(
        modelId: 'some-other-model',
        isAndroidPlatform: true,
        backendType: AiBackendType.llamaVulkan,
        available: true,
        compatible: true,
        successful: false,
      );

      expect(usable, isFalse);
    });
  });

  group('buildGemma4AndroidBackendPlan', () {
    test('prefers Vulkan on validated Adreno devices', () {
      final plan = buildGemma4AndroidBackendPlan(
        vulkanProbe: <String, dynamic>{
          'available': true,
          'compatible': true,
          'reason': 'Vulkan acceleration is available.',
          'deviceDescriptions': <String>['Adreno (TM) 750'],
        },
        qnnProbe: <String, dynamic>{
          'available': false,
          'compatible': false,
          'reason': 'No Qualcomm Hexagon / HTP device is available.',
        },
        experimentalVulkanEnabled: false,
        nativeVulkanBf16ShadersEnabled: true,
        autoDisabledBackends: const <AiBackendType>{},
      );

      expect(plan.preferredBackend, AiBackendType.llamaVulkan);
      expect(plan.driverApiLabel, 'Vulkan');
      expect(plan.headline, contains('Adreno'));
      expect(plan.vulkanReady, isTrue);
      expect(plan.qnnReady, isFalse);
      expect(plan.experimentalVulkanAvailable, isFalse);
    });

    test('uses guarded Vulkan on Samsung Xclipse by default', () {
      final plan = buildGemma4AndroidBackendPlan(
        vulkanProbe: <String, dynamic>{
          'available': true,
          'compatible': true,
          'reason': 'Vulkan acceleration is available.',
          'deviceDescriptions': <String>['Samsung Xclipse 940'],
        },
        qnnProbe: <String, dynamic>{
          'available': false,
          'compatible': false,
          'reason': 'No Qualcomm Hexagon / HTP device is available.',
        },
        experimentalVulkanEnabled: false,
        nativeVulkanBf16ShadersEnabled: true,
        autoDisabledBackends: const <AiBackendType>{},
      );

      expect(plan.preferredBackend, AiBackendType.llamaVulkan);
      expect(plan.driverApiLabel, 'Vulkan');
      expect(plan.headline, contains('Xclipse'));
      expect(plan.vulkanReady, isTrue);
      expect(plan.qnnReady, isFalse);
      expect(plan.details, contains('automatically disable Vulkan'));
    });

    test('prefers QNN when Snapdragon NPU is available', () {
      final plan = buildGemma4AndroidBackendPlan(
        vulkanProbe: <String, dynamic>{
          'available': true,
          'compatible': true,
          'reason': 'Vulkan acceleration is available.',
          'deviceDescriptions': <String>['Adreno (TM) 750'],
        },
        qnnProbe: <String, dynamic>{
          'available': true,
          'compatible': true,
          'reason': 'Qualcomm Hexagon / QNN acceleration is available.',
        },
        experimentalVulkanEnabled: false,
        nativeVulkanBf16ShadersEnabled: true,
        autoDisabledBackends: const <AiBackendType>{},
      );

      expect(plan.preferredBackend, AiBackendType.androidQnnNpu);
      expect(plan.driverApiLabel, 'QNN / Hexagon');
      expect(plan.vulkanReady, isTrue);
      expect(plan.qnnReady, isTrue);
      expect(plan.qnnStatus, contains('available'));
      expect(plan.qnnStatus, contains('not certified'));
      expect(plan.headline, contains('uncertified'));
      expect(plan.details, contains('benchmark both QNN and Vulkan'));
      expect(plan.details, contains('not certified'));
    });

    test('surfaces probe error fields in the Android acceleration plan', () {
      final plan = buildGemma4AndroidBackendPlan(
        vulkanProbe: <String, dynamic>{
          'available': false,
          'compatible': false,
          'error': 'Vulkan loader failed before device enumeration.',
        },
        qnnProbe: <String, dynamic>{
          'available': false,
          'compatible': false,
          'error': 'QNN backend library was not found.',
        },
        experimentalVulkanEnabled: false,
        nativeVulkanBf16ShadersEnabled: true,
        autoDisabledBackends: const <AiBackendType>{},
      );

      expect(plan.preferredBackend, AiBackendType.llamaCpu);
      expect(
          plan.vulkanStatus, 'Vulkan loader failed before device enumeration.');
      expect(plan.qnnStatus, 'QNN backend library was not found.');
    });

    test(
        'keeps unknown GPUs on CPU until the unified benchmark path supports them',
        () {
      final plan = buildGemma4AndroidBackendPlan(
        vulkanProbe: <String, dynamic>{
          'available': true,
          'compatible': true,
          'reason': 'Vulkan acceleration is available.',
          'deviceDescriptions': <String>['Vulkan GPU Family 99'],
        },
        qnnProbe: <String, dynamic>{
          'available': false,
          'compatible': false,
          'reason': 'No Qualcomm Hexagon / HTP device is available.',
        },
        experimentalVulkanEnabled: false,
        nativeVulkanBf16ShadersEnabled: true,
        autoDisabledBackends: const <AiBackendType>{},
      );

      expect(plan.preferredBackend, AiBackendType.llamaCpu);
      expect(plan.driverApiLabel, 'CPU');
      expect(plan.vulkanReady, isTrue);
      expect(plan.qnnReady, isFalse);
      expect(plan.experimentalVulkanAvailable, isTrue);
      expect(plan.details, contains('supported benchmark path'));
    });

    test('respects auto-disabled risky backends in the device plan', () {
      final plan = buildGemma4AndroidBackendPlan(
        vulkanProbe: <String, dynamic>{
          'available': true,
          'compatible': true,
          'reason': 'Vulkan acceleration is available.',
          'deviceDescriptions': <String>['Adreno (TM) 750'],
        },
        qnnProbe: <String, dynamic>{
          'available': true,
          'compatible': true,
          'reason': 'Qualcomm Hexagon / QNN acceleration is available.',
        },
        experimentalVulkanEnabled: false,
        nativeVulkanBf16ShadersEnabled: true,
        autoDisabledBackends: const <AiBackendType>{
          AiBackendType.llamaVulkan,
          AiBackendType.androidQnnNpu,
        },
      );

      expect(plan.preferredBackend, AiBackendType.llamaCpu);
      expect(plan.vulkanStatus, contains('turned off'));
      expect(plan.qnnStatus, contains('turned off'));
      expect(plan.vulkanReady, isFalse);
      expect(plan.qnnReady, isFalse);
    });

    test('explains CPU fallback when the native build lacks BF16 shaders', () {
      final plan = buildGemma4AndroidBackendPlan(
        vulkanProbe: <String, dynamic>{
          'available': false,
          'compatible': false,
          'reason': 'Vulkan acceleration is not available in this build.',
        },
        qnnProbe: <String, dynamic>{
          'available': false,
          'compatible': false,
          'reason': 'No Qualcomm Hexagon / HTP device is available.',
        },
        experimentalVulkanEnabled: false,
        nativeVulkanBf16ShadersEnabled: false,
        autoDisabledBackends: const <AiBackendType>{},
      );

      expect(plan.preferredBackend, AiBackendType.llamaCpu);
      expect(plan.details, contains('BF16-capable native build'));
      expect(plan.vulkanStatus, contains('BF16 shader variants'));
    });
  });

  group('AiRuntimeManager initialization recovery', () {
    test('retries after a transient missing local model failure', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_manager_test_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final engine = _RetryingLocalModelEngine();
      final downloader = _RecordingManagedModelDownloader();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: downloader,
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        selectedBackend: AiBackendType.androidLiteRtLm,
        rankedBackends: const <AiBackendType>[
          AiBackendType.androidLiteRtLm,
        ],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );

      await manager.initialize();

      expect(engine.warmModelCalls, 0);
      await manager.installModel('gemma-4-e2b-it-litert-lm');
      final reply = await manager.processChat('hello');

      expect(downloader.calls, 1);
      expect(reply, 'chat-ok');
      expect(engine.lastProcessChatRuntimeProfile,
          contains('litert_executor=cpu'));
    });
  });

  group('managed model flow', () {
    test(
        'processNote uses the low-impact runtime profile on single-lane note work',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_note_low_impact_profile_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-q4_k_m',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-q4_k_m');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResult = AiProcessResult.success(
          refinedText: 'done',
          suggestions: const [],
        );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        isAndroidRuntimeOverride: true,
      );

      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        selectedBackend: AiBackendType.androidLiteRtLm,
        rankedBackends: const <AiBackendType>[
          AiBackendType.androidLiteRtLm,
        ],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );

      await manager.initialize();
      await manager.processNote('hello');

      expect(
        engine.lastProcessNoteRuntimeProfile,
        startsWith('background_low_impact'),
      );
    });

    test(
        'hidden Android drain forces CPU note routing even when Vulkan is selected',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_hidden_drain_cpu_route_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-q4_k_m',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-q4_k_m');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResult = AiProcessResult.success(
          refinedText: 'done',
          suggestions: const [],
        );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        isAndroidRuntimeOverride: true,
      );

      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-q4_k_m',
        selectedBackend: AiBackendType.llamaVulkan,
        rankedBackends: const <AiBackendType>[AiBackendType.llamaVulkan],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );

      await manager.setHiddenBackgroundDrainActive(true, 'app_hidden');
      await manager.processNote('hello');

      expect(engine.lastProcessNoteBackendType, AiBackendType.llamaCpu);
      expect(
        engine.lastProcessNoteRuntimeProfile,
        startsWith('background_low_impact'),
      );
      expect(
        manager.currentPerformanceDiagnostics()['hiddenBackgroundDrainActive'],
        isTrue,
      );
    });

    test('processNote releases the runtime after the note path goes idle',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_note_idle_release_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-q4_k_m',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it-Q4_K_M.gguf',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-q4_k_m');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResult = AiProcessResult.success(
          refinedText: 'done',
          suggestions: const [],
        );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        isAndroidRuntimeOverride: true,
        noteIdleReleaseDelayOverride: const Duration(milliseconds: 5),
      );

      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-q4_k_m',
        selectedBackend: AiBackendType.llamaCpu,
        rankedBackends: const <AiBackendType>[AiBackendType.llamaCpu],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );

      await manager.initialize();
      await manager.processNote('hello');
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      expect(
        manager.currentRuntimeControlStatus.residency.name,
        'unloaded',
      );
    });

    test(
        'manual runtime-changing actions are rejected while hidden drain is active',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_hidden_drain_manual_block_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 5, 12),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine()..localModelAvailable = true,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.setHiddenBackgroundDrainActive(true, 'app_hidden');

      Future<void> expectHiddenDrainBlocked(Future<void> future) async {
        await expectLater(
          future,
          throwsA(
            isA<StateError>().having(
              (error) => error.toString(),
              'message',
              contains('Hidden background drain is active right now.'),
            ),
          ),
        );
      }

      await expectHiddenDrainBlocked(
        manager.setLiteRtExecutorPreference(AiLiteRtExecutorPreference.gpu),
      );
      await expectHiddenDrainBlocked(manager.runBenchmarkNow());
      await expectHiddenDrainBlocked(manager.recheckCompatibility());
    });

    test(
        'app resume clears stale hidden drain state before a manual load action',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_hidden_drain_resume_recovery_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 5, 12),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.setHiddenBackgroundDrainActive(true, 'app_hidden');
      manager.recordUserInteraction(reason: 'app_resumed');
      await manager.loadRuntimeNow();

      expect(
        manager.currentPerformanceDiagnostics()['hiddenBackgroundDrainActive'],
        isFalse,
      );
      expect(engine.warmModelCalls, greaterThanOrEqualTo(1));
    });

    test(
        'currentPerformanceDiagnostics exposes note attribution fields at rest',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        isAndroidRuntimeOverride: true,
      );

      final diagnostics = manager.currentPerformanceDiagnostics();
      expect(diagnostics['runtimeBusy'], isFalse);
      expect(diagnostics['runtimeBusyReason'], isNull);
      expect(diagnostics['activeInferenceCount'], 0);
      expect(diagnostics['activeNoteInferenceCount'], 0);
      expect(diagnostics['activeBackgroundInferenceCount'], 0);
      expect(diagnostics['activeDetachedBackgroundEngineCount'], 0);
      expect(diagnostics['usingBackgroundEngine'], isFalse);
      expect(diagnostics['parallelSupported'], isFalse);
      expect(diagnostics['scenarioRunActive'], isFalse);
      expect(diagnostics['scenarioRunId'], isNull);
      expect(diagnostics['scenarioMode'], isNull);
      expect(diagnostics['scenarioRouteLockActive'], isFalse);
    });

    test('currentPerformanceDiagnostics exposes scenario note-route lock state',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        isAndroidRuntimeOverride: true,
      );

      manager.setScenarioRunDiagnosticsContext(
        runId: 'run-123',
        mode: 'action_recall_smoke',
      );
      await manager.withScenarioNoteBackendLock(
        backendType: AiBackendType.androidLiteRtLm,
        reason: 'scenario_run:action_recall_smoke',
        run: () async {
          final diagnostics = manager.currentPerformanceDiagnostics();
          expect(diagnostics['scenarioRunActive'], isTrue);
          expect(diagnostics['scenarioRunId'], 'run-123');
          expect(diagnostics['scenarioMode'], 'action_recall_smoke');
          expect(diagnostics['scenarioRouteLockActive'], isTrue);
          expect(
            diagnostics['scenarioRouteLockBackend'],
            AiBackendType.androidLiteRtLm.value,
          );
          expect(
            diagnostics['scenarioRouteLockReason'],
            'scenario_run:action_recall_smoke',
          );
        },
      );

      manager.setScenarioRunDiagnosticsContext();
      final after = manager.currentPerformanceDiagnostics();
      expect(after['scenarioRunActive'], isFalse);
      expect(after['scenarioRunId'], isNull);
      expect(after['scenarioMode'], isNull);
      expect(after['scenarioRouteLockActive'], isFalse);
      expect(after['scenarioRouteLockBackend'], isNull);
      expect(after['scenarioRouteLockReason'], isNull);
    });

    test('seeds Gemma 4 LiteRT-LM as the default active model', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);

      await _seedBundledModelsForTesting(db, repository);
      final model = await repository.getActiveModel();

      expect(model, isNotNull);
      expect(model!.modelId, 'gemma-4-e2b-it-litert-lm');
      expect(model.installSource, AiModelInstallSource.appManagedDownload);
      expect(model.installState, AiModelInstallState.notDownloaded);
      expect(model.isPreinstalled, isFalse);
    });

    test(
        'initialize falls back to GGUF when the default LiteRT model is unsupported in the current native runtime',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_default_litert_fallback_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine()..localModelAvailable = true,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': false,
          'error': 'LiteRT unavailable on this native runtime.',
        },
        isAndroidRuntimeOverride: true,
      );
      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-q4_k_m',
        selectedBackend: AiBackendType.llamaCpu,
        rankedBackends: const <AiBackendType>[AiBackendType.llamaCpu],
        selectionReason: 'Test fallback selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );

      await manager.initialize();

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-4-e2b-it-q4_k_m');
    });

    test(
        'initialize defers warmup when downloadable LiteRT Gemma is not present',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_downloadable_init_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final engine = _RetryingLocalModelEngine();
      final downloader = _ThrowingManagedModelDownloader();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: downloader,
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      await manager.initialize();

      expect(engine.warmModelCalls, 0);
      expect(downloader.calls, 0);
      final litertModel =
          await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(litertModel, isNotNull);
      expect(litertModel!.installState, AiModelInstallState.notDownloaded);
    });

    test(
        'initialize resets stale downloading state when no managed model file exists',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_stale_download_state_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _ThrowingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
      );

      await manager.initialize();

      final litertModel =
          await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(litertModel, isNotNull);
      expect(litertModel!.installState, AiModelInstallState.notDownloaded);
      expect(litertModel.installedPath, isNull);
    });

    test(
        'initialize does not immediately warm or auto-calibrate on first launch',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_startup_maintenance_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final ggufPath =
          '${tempDir.path}${Platform.pathSeparator}$aiGemma4GgufModelName';
      final ggufFile = File(ggufPath);
      await _writeTinyTestModelFile(ggufFile);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-q4_k_m',
        installState: AiModelInstallState.ready,
        installedPath: ggufPath,
        installedAt: DateTime(2026, 5, 21, 9),
      );
      await repository.setActiveModel('gemma-4-e2b-it-q4_k_m');
      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        autoScheduleStartupMaintenanceOverride: false,
      );

      await manager.initialize();

      expect(engine.warmModelCalls, 0);
      expect(engine.benchmarkRuntimeProfiles, isEmpty);
      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      final selection = await repository.getSelection(
        deviceKey: manager.deviceKey,
        modelId: activeModel!.modelId,
      );
      expect(selection, isNotNull);
      expect(
        selection!.calibrationState,
        AiCalibrationState.neverRun.value,
      );
    });

    test('startup maintenance skips passive warmup-only startup work',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_startup_maintenance_quiet_window_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final gemmaPath =
          '${tempDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm';
      final gemmaFile = File(gemmaPath);
      await _writeTinyTestModelFile(gemmaFile);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: gemmaPath,
        installedAt: DateTime(2026, 5, 21, 9),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..probeResultsByRuntimeProfile['standard;litert_executor=cpu'] =
            <String, dynamic>{
          'available': true,
          'compatible': true,
          'successful': true,
          'selectedRuntimeBackend': 'cpu',
        };
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
        startupMaintenanceInitialDelayOverride: Duration.zero,
        startupMaintenancePollDelayOverride: const Duration(milliseconds: 10),
        startupMaintenanceInteractionQuietPeriodOverride: const Duration(
          milliseconds: 120,
        ),
        startupMaintenanceCalibrationQuietPeriodOverride: const Duration(
          milliseconds: 120,
        ),
        autoScheduleStartupMaintenanceOverride: true,
      );
      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-q4_k_m',
        selectedBackend: AiBackendType.llamaCpu,
        rankedBackends: const <AiBackendType>[AiBackendType.llamaCpu],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );
      await manager.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(engine.warmModelCalls, 0);
      expect(engine.lastProbeBackendType, isNull);
    });

    test('recent interaction extends the startup calibration gate', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_startup_maintenance_interaction_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final ggufPath =
          '${tempDir.path}${Platform.pathSeparator}$aiGemma4GgufModelName';
      final ggufFile = File(ggufPath);
      await _writeTinyTestModelFile(ggufFile);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-q4_k_m',
        installState: AiModelInstallState.ready,
        installedPath: ggufPath,
        installedAt: DateTime(2026, 5, 21, 9),
      );
      await repository.setActiveModel('gemma-4-e2b-it-q4_k_m');
      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        startupMaintenanceInitialDelayOverride: Duration.zero,
        startupMaintenancePollDelayOverride: const Duration(milliseconds: 10),
        startupMaintenanceInteractionQuietPeriodOverride: const Duration(
          milliseconds: 120,
        ),
        startupMaintenanceCalibrationQuietPeriodOverride: const Duration(
          milliseconds: 120,
        ),
        autoScheduleStartupMaintenanceOverride: true,
      );

      await manager.initialize();
      manager.recordUserInteraction(reason: 'test_recent_navigation');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(engine.lastProbeBackendType, isNull);

      final calibrationDeadline = DateTime.now().add(
        const Duration(seconds: 1),
      );
      while (engine.lastProbeBackendType == null &&
          DateTime.now().isBefore(calibrationDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(engine.lastProbeBackendType, isNotNull);
    });

    test(
        'first-launch maintenance keeps the longer quiet-period gate before any early work',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_startup_maintenance_calibration_quiet_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final gemmaPath =
          '${tempDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm';
      final gemmaFile = File(gemmaPath);
      await _writeTinyTestModelFile(gemmaFile);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: gemmaPath,
        installedAt: DateTime(2026, 5, 21, 9),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..probeResultsByRuntimeProfile['standard;litert_executor=cpu'] =
            <String, dynamic>{
          'available': true,
          'compatible': true,
          'successful': true,
          'selectedRuntimeBackend': 'cpu',
        };
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
        startupMaintenanceInitialDelayOverride: Duration.zero,
        startupMaintenancePollDelayOverride: const Duration(milliseconds: 10),
        startupMaintenanceInteractionQuietPeriodOverride: const Duration(
          milliseconds: 80,
        ),
        startupMaintenanceCalibrationQuietPeriodOverride: const Duration(
          milliseconds: 220,
        ),
        autoScheduleStartupMaintenanceOverride: true,
      );

      await manager.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(engine.lastProbeBackendType, isNull);
      expect(engine.warmModelCalls, 0);
    });

    test(
        'failed startup calibration stays skipped until the user triggers a manual recheck',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_startup_maintenance_failed_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final gemmaPath =
          '${tempDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm';
      final gemmaFile = File(gemmaPath);
      await _writeTinyTestModelFile(gemmaFile);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: gemmaPath,
        installedAt: DateTime(2026, 5, 21, 9),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..probeResultsByRuntimeProfile['standard;litert_executor=cpu'] =
            <String, dynamic>{
          'available': true,
          'compatible': true,
          'successful': true,
          'selectedRuntimeBackend': 'cpu',
        };
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
        startupMaintenanceInitialDelayOverride: Duration.zero,
        startupMaintenancePollDelayOverride: const Duration(milliseconds: 10),
        startupMaintenanceInteractionQuietPeriodOverride: const Duration(
          milliseconds: 80,
        ),
        startupMaintenanceCalibrationQuietPeriodOverride: const Duration(
          milliseconds: 80,
        ),
        autoScheduleStartupMaintenanceOverride: true,
      );
      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        selectedBackend: AiBackendType.androidLiteRtLm,
        rankedBackends: const <AiBackendType>[
          AiBackendType.androidLiteRtLm,
        ],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.failed,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );
      final baseline = DateTime.now();

      await manager.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 140));

      expect(engine.lastProbeBackendType, isNull);
      expect(engine.warmModelCalls, 0);
      final events = _runtimeEventsAfter(baseline);
      expect(
        events.any(
          (event) =>
              event.event == 'startup_maintenance_skipped' &&
              event.data['reason'] == 'failed_requires_manual_recheck',
        ),
        isTrue,
        reason:
            events.map((event) => '${event.event}:${event.data}').join('\n'),
      );
    });

    test(
        'interrupted running calibration is recovered once as backend-failure startup calibration',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_startup_maintenance_running_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final gemmaPath =
          '${tempDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm';
      final gemmaFile = File(gemmaPath);
      await _writeTinyTestModelFile(gemmaFile);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: gemmaPath,
        installedAt: DateTime(2026, 5, 21, 9),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..probeResultsByRuntimeProfile['standard;litert_executor=cpu'] =
            <String, dynamic>{
          'available': true,
          'compatible': true,
          'successful': true,
          'selectedRuntimeBackend': 'cpu',
        };
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
        startupMaintenanceInitialDelayOverride: Duration.zero,
        startupMaintenancePollDelayOverride: const Duration(milliseconds: 10),
        startupMaintenanceInteractionQuietPeriodOverride: const Duration(
          milliseconds: 80,
        ),
        startupMaintenanceCalibrationQuietPeriodOverride: const Duration(
          milliseconds: 80,
        ),
        autoScheduleStartupMaintenanceOverride: true,
      );
      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        selectedBackend: AiBackendType.androidLiteRtLm,
        rankedBackends: const <AiBackendType>[
          AiBackendType.androidLiteRtLm,
        ],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.running,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );
      final baseline = DateTime.now();

      await manager.initialize();

      final calibrationDeadline = DateTime.now().add(
        const Duration(milliseconds: 300),
      );
      while (engine.lastProbeBackendType == null &&
          DateTime.now().isBefore(calibrationDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      final events = _runtimeEventsAfter(baseline);
      expect(
        engine.lastProbeBackendType,
        AiBackendType.androidLiteRtLm,
        reason:
            events.map((event) => '${event.event}:${event.data}').join('\n'),
      );
      expect(
        events.any(
          (event) =>
              event.event == 'initialize_done' &&
              event.data['startupMaintenanceCalibrationTrigger'] ==
                  AiCalibrationTrigger.backendFailure.value,
        ),
        isTrue,
      );
    });

    test(
        'installModel downloads LiteRT Gemma into app storage when a source exists',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_downloadable_install_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final expectedModel =
          await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(expectedModel, isNotNull);
      final downloader = _RecordingManagedModelDownloader();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: downloader,
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.installModel('gemma-4-e2b-it-litert-lm');

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(downloader.calls, 1);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.installedPath, isNotNull);
      expect(File(model.installedPath!).existsSync(), isTrue);
      expect(
        File(model.installedPath!).lengthSync(),
        expectedModel!.expectedSizeBytes,
      );
      expect(model.downloadedBytes, isNull);
    });

    test('installModel persists app-managed download progress while active',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_downloadable_progress_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      const partialBytes = 64 * 1024 * 1024;
      final downloader = _ProgressReportingManagedModelDownloader(
        partialBytes: partialBytes,
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: downloader,
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      final installFuture = manager.installModel('gemma-4-e2b-it-litert-lm');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final inFlightModel =
          await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(inFlightModel, isNotNull);
      expect(inFlightModel!.installState, AiModelInstallState.downloading);
      expect(inFlightModel.downloadedBytes, partialBytes);

      await installFuture;

      final finalModel =
          await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(finalModel, isNotNull);
      expect(finalModel!.installState, AiModelInstallState.ready);
      expect(finalModel.downloadedBytes, isNull);
    });

    test('installModel enqueues Android managed downloads without blocking',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_enqueue_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.running,
          downloadedBytes: 123,
          totalBytes: 2583085056,
          localPath: '/tmp/gemma-4-E2B-it.litertlm.download',
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.installModel(
        'gemma-4-e2b-it-litert-lm',
        allowMetered: true,
      );

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.downloading);
      expect(model.downloadTaskId, 41);
      expect(model.downloadStagingPath, contains('gemma-4-E2B-it.litertlm'));
      expect(model.downloadedBytes, 0);
      expect(bridge.enqueueCalls, 1);
      expect(bridge.lastAllowMetered, isTrue);
    });

    test(
        'installModel starts Base AI download when a hosted source is configured',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_downloadable_fail_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final bridge = _FakeAndroidManagedModelDownloadBridge();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _ThrowingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.installModel('gemma-3-1b-it-litert-lm');

      final model = await repository.getModelById('gemma-3-1b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.downloading);
      expect(model.downloadTaskId, 41);
      expect(model.downloadStagingPath, contains('gemma3-1b-it-int4.litertlm'));
      expect(bridge.enqueueCalls, 1);
    });

    test('refreshInstalledModelStates detects a copied app-managed model file',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_refresh_downloaded_model_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final targetFile = File(
        '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma-4-E2B-it.litertlm',
      );
      await targetFile.parent.create(recursive: true);
      final writer = await targetFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(4096);
        await writer.flush();
      } finally {
        await writer.close();
      }

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _ThrowingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async {
          if (filePath != targetFile.path) {
            return false;
          }
          return File(filePath).exists();
        },
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.installedPath, targetFile.path);
    });

    test(
        'refreshInstalledModelStates verifies a legacy ready model once before preserving it',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_refresh_legacy_downloaded_model_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final targetFile = File(
        '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma-4-E2B-it.litertlm',
      );
      await targetFile.parent.create(recursive: true);
      final writer = await targetFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(4096);
        await writer.flush();
      } finally {
        await writer.close();
      }

      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: targetFile.path,
        installedAt: DateTime.utc(2026, 5, 1),
      );
      final verifier = _RecordingManagedModelArtifactVerifier();

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _ThrowingManagedModelDownloader(),
        managedModelArtifactVerifier: verifier,
        trustAppManagedReadyPlaceholderFilesOverride: false,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();
      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.installedPath, targetFile.path);
      expect(model.downloadedBytes, isNull);
      expect(verifier.verificationCalls, greaterThanOrEqualTo(2));
      expect(verifier.hashCalls, 1);
    });

    test(
        'refreshInstalledModelStates marks a partial managed download as failed with saved progress',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_refresh_partial_download_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(0),
      );

      final partialFile = File(
        '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma-4-E2B-it.litertlm.download',
      );
      await partialFile.parent.create(recursive: true);
      const partialBytes = 128 * 1024 * 1024;
      final writer = await partialFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(partialBytes);
        await writer.flush();
      } finally {
        await writer.close();
      }

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _ThrowingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.failed);
      expect(model.installedPath, isNull);
      expect(model.downloadedBytes, partialBytes);
      expect(model.downloadRetryCount, 0);
    });

    test(
        'refreshInstalledModelStates promotes a completed Android managed download into app storage',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_complete_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final stagedDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}staged',
      )..createSync(recursive: true);
      final stagedFile = File(
        '${stagedDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm.download',
      );
      final writer = await stagedFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(4096);
        await writer.flush();
      } finally {
        await writer.close();
      }

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(0),
        downloadTaskId: const Value(41),
        downloadStagingPath: Value(stagedFile.path),
      );
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.successful,
          downloadedBytes: 4096,
          totalBytes: 4096,
          localPath: stagedFile.path,
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.downloadTaskId, isNull);
      expect(model.downloadStagingPath, isNull);
      expect(model.installedPath, isNotNull);
      expect(File(model.installedPath!).existsSync(), isTrue);
      expect(stagedFile.existsSync(), isFalse);
    });

    test(
        'refreshInstalledModelStates recovers a completed staging file after download manager restart loss',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_recover_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final stagedDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}staged',
      )..createSync(recursive: true);
      final stagedFile = File(
        '${stagedDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm.download',
      );
      final writer = await stagedFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(4096);
        await writer.flush();
      } finally {
        await writer.close();
      }

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(4096),
        downloadTotalBytes: const Value(4096),
        downloadTaskId: const Value(41),
        downloadStagingPath: Value(stagedFile.path),
        downloadStatusDetail: const Value('download_complete'),
      );
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.notFound,
          downloadedBytes: 0,
          totalBytes: 0,
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.downloadTaskId, isNull);
      expect(model.downloadStagingPath, isNull);
      expect(model.downloadStatusDetail, isNull);
      expect(model.installedPath, isNotNull);
      expect(File(model.installedPath!).existsSync(), isTrue);
      expect(stagedFile.existsSync(), isFalse);
    });

    test(
        'refreshInstalledModelStates trusts an already promoted final file when android download manager still reports success',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_promoted_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final expectedDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}models',
      )..createSync(recursive: true);
      final finalFile = File(
        '${expectedDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm',
      );
      final writer = await finalFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(4096);
        await writer.flush();
      } finally {
        await writer.close();
      }

      final missingStagedPath =
          '${tempDir.path}${Platform.pathSeparator}managed_models${Platform.pathSeparator}gemma-4-E2B-it.litertlm.download';
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(4096),
        downloadTotalBytes: const Value(4096),
        downloadTaskId: const Value(41),
        downloadStagingPath: Value(missingStagedPath),
        downloadStatusDetail: const Value('download_complete'),
      );
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.successful,
          downloadedBytes: 4096,
          totalBytes: 4096,
          localPath: missingStagedPath,
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.downloadTaskId, isNull);
      expect(model.installedPath, finalFile.path);
    });

    test(
        'initialize recovers an already promoted final file before waiting for download',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_initialize_promoted_model_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final expectedDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}models',
      )..createSync(recursive: true);
      final finalFile = File(
        '${expectedDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm',
      );
      final writer = await finalFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(4096);
        await writer.flush();
      } finally {
        await writer.close();
      }

      final missingStagedPath =
          '${tempDir.path}${Platform.pathSeparator}managed_models${Platform.pathSeparator}gemma-4-E2B-it.litertlm.download';
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(4096),
        downloadTotalBytes: const Value(4096),
        downloadTaskId: const Value(41),
        downloadStagingPath: Value(missingStagedPath),
        downloadStatusDetail: const Value('download_complete'),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.successful,
          downloadedBytes: 4096,
          totalBytes: 4096,
          localPath: missingStagedPath,
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine()..localModelAvailable = true,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.initialize();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.downloadTaskId, isNull);
      expect(model.installedPath, finalFile.path);
    });

    test(
        'refreshInstalledModelStates coalesces concurrent managed-download recovery passes',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_coalesce_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final stagedDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}staged',
      )..createSync(recursive: true);
      final stagedFile = File(
        '${stagedDir.path}${Platform.pathSeparator}gemma-4-E2B-it.litertlm.download',
      );
      final writer = await stagedFile.open(mode: FileMode.writeOnly);
      try {
        await writer.truncate(4096);
        await writer.flush();
      } finally {
        await writer.close();
      }

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(4096),
        downloadTotalBytes: const Value(4096),
        downloadTaskId: const Value(41),
        downloadStagingPath: Value(stagedFile.path),
        downloadStatusDetail: const Value('download_complete'),
      );
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.successful,
          downloadedBytes: 4096,
          totalBytes: 4096,
          localPath: stagedFile.path,
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await Future.wait(<Future<void>>[
        manager.refreshInstalledModelStates(),
        manager.refreshInstalledModelStates(),
      ]);

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(bridge.queryCalls, 1);
    });

    test(
        'refreshInstalledModelStates updates a paused Android managed download with waiting-for-network status',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_paused_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(64),
        downloadTotalBytes: const Value(2588147712),
        downloadTaskId: const Value(41),
        downloadStagingPath:
            const Value('/tmp/gemma-4-E2B-it.litertlm.download'),
        downloadStatusDetail: const Value('queued'),
      );
      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.paused,
          downloadedBytes: 64,
          totalBytes: 2588147712,
          localPath: '/tmp/gemma-4-E2B-it.litertlm.download',
          statusDetail: 'waiting_for_network',
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.downloading);
      expect(model.downloadTaskId, 41);
      expect(model.downloadStatusDetail, 'waiting_for_network');
      expect(model.downloadedBytes, 64);
      expect(model.downloadTotalBytes, 2588147712);
    });

    test(
        'refreshInstalledModelStates prefers QtO Pro AI when both LiteRT models are ready and no manual choice exists',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_auto_prefer_pro_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      Future<String> writeModelFile(String fileName, int size) async {
        final file = File(
          '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}$fileName',
        );
        await file.parent.create(recursive: true);
        final writer = await file.open(mode: FileMode.writeOnly);
        try {
          await writer.truncate(size);
          await writer.flush();
        } finally {
          await writer.close();
        }
        return file.path;
      }

      final basePath = await writeModelFile('gemma3-1b-it-int4.litertlm', 4096);
      final proPath = await writeModelFile('gemma-4-E2B-it.litertlm', 4096);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );
      await repository.setActiveModel('gemma-3-1b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: basePath,
        installedAt: DateTime(2026, 5, 25, 13, 0),
      );
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: proPath,
        installedAt: DateTime(2026, 5, 25, 13, 0),
      );

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine()..localModelAvailable = true,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-4-e2b-it-litert-lm');
    });

    test(
        'refreshInstalledModelStates preserves an explicit manual model choice when both LiteRT models are ready',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_keep_manual_model_choice_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      Future<String> writeModelFile(String fileName, int size) async {
        final file = File(
          '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}$fileName',
        );
        await file.parent.create(recursive: true);
        final writer = await file.open(mode: FileMode.writeOnly);
        try {
          await writer.truncate(size);
          await writer.flush();
        } finally {
          await writer.close();
        }
        return file.path;
      }

      final basePath = await writeModelFile('gemma3-1b-it-int4.litertlm', 4096);
      final proPath = await writeModelFile('gemma-4-E2B-it.litertlm', 4096);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: basePath,
        installedAt: DateTime(2026, 5, 25, 13, 0),
      );
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: proPath,
        installedAt: DateTime(2026, 5, 25, 13, 0),
      );

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine()..localModelAvailable = true,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.switchActiveModel('gemma-3-1b-it-litert-lm');
      await manager.refreshInstalledModelStates();

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-3-1b-it-litert-lm');
    });

    test(
        'refreshInstalledModelStates retries a transient Android managed download failure',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_retry_transient_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await (db.update(db.aiModelLibrary)
            ..where(
              (t) => t.modelId.isIn(
                const <String>[
                  'gemma-3-1b-it-litert-lm',
                  'gemma-4-e2b-it-litert-lm',
                ],
              ),
            ))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(512),
        downloadTotalBytes: const Value(584417280),
        downloadTaskId: const Value(41),
        downloadStagingPath:
            const Value('/tmp/gemma3-1b-it-int4.litertlm.download'),
        downloadStatusDetail: const Value('downloading'),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.failed,
          downloadedBytes: 512,
          totalBytes: 584417280,
          localPath: '/tmp/gemma3-1b-it-int4.litertlm.download',
          statusDetail: 'download_failed_http',
          failureReason: 'download_http_data_error',
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine()..localModelAvailable = true,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-3-1b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.downloading);
      expect(bridge.enqueueCalls, 1);
    });

    test(
        'refreshInstalledModelStates does not retry after the automatic retry cap is reached',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_retry_capped_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(512),
        downloadTotalBytes: const Value(584417280),
        downloadTaskId: const Value(41),
        downloadStagingPath:
            const Value('/tmp/gemma3-1b-it-int4.litertlm.download'),
        downloadStatusDetail: const Value('downloading'),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.failed,
          downloadedBytes: 512,
          totalBytes: 584417280,
          localPath: '/tmp/gemma3-1b-it-int4.litertlm.download',
          statusDetail: 'download_failed_http',
          failureReason: 'download_http_data_error',
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine()..localModelAvailable = true,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.refreshInstalledModelStates();
      await manager.refreshInstalledModelStates();
      await manager.refreshInstalledModelStates();
      await manager.refreshInstalledModelStates();

      final model = await repository.getModelById('gemma-3-1b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.failed);
      expect(bridge.enqueueCalls, lessThanOrEqualTo(3));
    });

    test('installModel does not restart a ready Android managed download',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_ready_install_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final targetFile = File(
        '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma3-1b-it-int4.litertlm',
      );
      await _writeTinyTestModelFile(targetFile);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: targetFile.path,
        installedAt: DateTime(2026, 5, 24, 22, 0),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.installModel('gemma-3-1b-it-litert-lm');

      final model = await repository.getModelById('gemma-3-1b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.installedPath, targetFile.path);
      expect(bridge.enqueueCalls, 0);
    });

    test(
        'switchActiveModel activates a ready Android managed model without restarting download',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_ready_switch_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final targetFile = File(
        '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma3-1b-it-int4.litertlm',
      );
      await _writeTinyTestModelFile(targetFile);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: targetFile.path,
        installedAt: DateTime(2026, 5, 24, 22, 0),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.switchActiveModel('gemma-3-1b-it-litert-lm');

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-3-1b-it-litert-lm');
      final model = await repository.getModelById('gemma-3-1b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.ready);
      expect(model.installedPath, targetFile.path);
      expect(bridge.enqueueCalls, 0);
    });

    test(
        'switchActiveModel does not activate a managed model that is still downloading',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_pending_switch_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final bridge = _FakeAndroidManagedModelDownloadBridge(
        queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.running,
          downloadedBytes: 123,
          totalBytes: 584417280,
          localPath: '/tmp/gemma3-1b-it-int4.litertlm.download',
        ),
      );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await expectLater(
        manager.switchActiveModel('gemma-3-1b-it-litert-lm'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('still downloading'),
          ),
        ),
      );

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, isNot('gemma-3-1b-it-litert-lm'));
      final model = await repository.getModelById('gemma-3-1b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.downloading);
      expect(bridge.enqueueCalls, 1);
    });

    test('removeModel cancels an inactive managed download', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_remove_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await (db.update(db.aiModelLibrary)
            ..where(
              (t) => t.modelId.isIn(
                const <String>[
                  'gemma-3-1b-it-litert-lm',
                  'gemma-4-e2b-it-litert-lm',
                ],
              ),
            ))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(4096),
        ),
      );
      await repository.setActiveModel('gemma-3-1b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
        downloadedBytes: const Value(123),
        downloadTaskId: const Value(41),
        downloadStagingPath:
            const Value('/tmp/gemma-4-E2B-it.litertlm.download'),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.removeModel('gemma-4-e2b-it-litert-lm');

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.notDownloaded);
      expect(model.downloadTaskId, isNull);
      expect(bridge.cancelCalls, 1);
    });

    test('removeModel deletes the active managed model and falls back',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_android_managed_remove_active_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma3-1b-it-int4.litertlm',
        installedAt: DateTime(2026, 5, 25, 23, 0),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 25, 23, 0),
      );

      final bridge = _FakeAndroidManagedModelDownloadBridge();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        androidManagedModelDownloadBridge: bridge,
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      addTearDown(manager.dispose);

      await manager.removeModel('gemma-4-e2b-it-litert-lm');

      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.notDownloaded);
      expect(model.installedPath, isNull);

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-3-1b-it-litert-lm');
      expect(bridge.cancelCalls, 0);
    });

    test(
        'processChat can recover while the selected managed model is still downloading',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_downloading_model_chat_guard_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.downloading,
        installedPath: null,
        installedAt: null,
      );

      final engine = _RetryingLocalModelEngine();
      final downloader = _RecordingManagedModelDownloader();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: downloader,
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      final response = await manager.processChat('hello');

      expect(response, 'chat-ok');
      expect(engine.processChatCalls, 1);
    });

    test('installModel rejects LiteRT-LM before any download starts', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_unsupported_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final downloader = _RecordingManagedModelDownloader();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: downloader,
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': false,
          'error': 'LiteRT-LM is not available in this native runtime.',
        },
        isAndroidRuntimeOverride: true,
      );

      await expectLater(
        manager.installModel('gemma-4-e2b-it-litert-lm'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('LiteRT-LM'),
          ),
        ),
      );

      expect(downloader.calls, 0);
      final model = await repository.getModelById('gemma-4-e2b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installState, AiModelInstallState.notDownloaded);
    });

    test('calibration selects LiteRT-LM when native support is explicit',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_supported_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(16),
        ),
      );

      final localModelPath = File(
        '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma-4-E2B-it.litertlm',
      );
      await localModelPath.parent.create(recursive: true);
      final sink = await localModelPath.open(mode: FileMode.writeOnly);
      try {
        await sink.truncate(16);
        await sink.flush();
      } finally {
        await sink.close();
      }

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.runCalibration(
        trigger: AiCalibrationTrigger.manualRerun,
        targetModelId: 'gemma-4-e2b-it-litert-lm',
        allowFullBenchmark: true,
      );

      final selection = await repository.getSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
      );
      final profiles = await repository.getProfiles(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
      );

      expect(selection, isNotNull);
      expect(selection!.selectedBackend, AiBackendType.androidLiteRtLm.value);
      expect(
        profiles.map((item) => item.backendType).toSet(),
        <String>{AiBackendType.androidLiteRtLm.value},
      );
      expect(
        profiles
            .map((item) => item.runtimeExecutor)
            .whereType<String>()
            .toSet(),
        {'cpu', 'gpu'},
      );
    });

    test(
        'LiteRT speed benchmark is disabled while mixed-device safety is hardened',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_quick_benchmark_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(2583085056),
          installState: Value(AiModelInstallState.ready),
          installedPath: Value('/tmp/gemma-4-E2B-it.litertlm'),
        ),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        manualLocalModelDetector: (model) async {
          if (model.modelId == 'gemma-3-1b-it-litert-lm') {
            return '/tmp/gemma3-1b-it-int4.litertlm';
          }
          return null;
        },
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.runSpeedBenchmarkNow();

      expect(
        engine.benchmarkRuntimeProfiles,
        containsAll(<String>[
          'standard;litert_executor=cpu',
          'standard;litert_executor=gpu',
        ]),
      );
    });

    test('LiteRT quick benchmark can rerun in the same app session', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_quick_benchmark_repeat_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(2583085056),
          installState: Value(AiModelInstallState.ready),
          installedPath: Value('/tmp/gemma-4-E2B-it.litertlm'),
        ),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        manualLocalModelDetector: (model) async {
          if (model.modelId == 'gemma-3-1b-it-litert-lm') {
            return '/tmp/gemma3-1b-it-int4.litertlm';
          }
          return null;
        },
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.runSpeedBenchmarkNow();
      await manager.runSpeedBenchmarkNow();

      expect(
        engine.benchmarkRuntimeProfiles,
        containsAll(<String>[
          'standard;litert_executor=cpu',
          'standard;litert_executor=gpu',
        ]),
      );
      expect(engine.benchmarkRuntimeProfiles.length, greaterThanOrEqualTo(4));
    });

    test(
        'quick benchmark is blocked for the session after an unfinished previous benchmark marker is recovered',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_quick_benchmark_recovered_crash_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final diagnostics = AppDiagnosticsService.instance;
      diagnostics.setDeviceContext(const <String, Object?>{
        'processSessionId': 'previous-session',
        'processId': 444,
      });
      await diagnostics.beginDangerousOperation(
        operation: 'runtime.quick_benchmark',
        scope: 'ai.runtime',
        data: const <String, Object?>{
          'kind': 'quick_benchmark',
        },
      );
      diagnostics.setDeviceContext(const <String, Object?>{
        'processSessionId': 'current-session',
        'processId': 555,
      });
      await diagnostics.recoverUnfinishedDangerousOperation();

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(2583085056),
          installState: Value(AiModelInstallState.ready),
          installedPath: Value('/tmp/gemma-4-E2B-it.litertlm'),
        ),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        manualLocalModelDetector: (model) async {
          if (model.modelId == 'gemma-3-1b-it-litert-lm') {
            return '/tmp/gemma3-1b-it-int4.litertlm';
          }
          return null;
        },
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await expectLater(
        manager.runSpeedBenchmarkNow(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('previous session did not finish cleanly'),
          ),
        ),
      );
      expect(engine.benchmarkRuntimeProfiles, isEmpty);
    });

    test(
        'backend check still runs after recovering an unfinished previous benchmark marker',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_backend_check_after_recovered_benchmark_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final diagnostics = AppDiagnosticsService.instance;
      diagnostics.setDeviceContext(const <String, Object?>{
        'processSessionId': 'previous-session',
        'processId': 444,
      });
      await diagnostics.beginDangerousOperation(
        operation: 'runtime.quick_benchmark',
        scope: 'ai.runtime',
        data: const <String, Object?>{
          'kind': 'quick_benchmark',
        },
      );
      diagnostics.setDeviceContext(const <String, Object?>{
        'processSessionId': 'current-session',
        'processId': 555,
      });
      await diagnostics.recoverUnfinishedDangerousOperation();

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 5, 12),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();
      await manager.clearAcceleratorLock();

      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      expect(engine.lastProbeBackendType, AiBackendType.androidLiteRtLm);
    });

    test(
        'LiteRT deep benchmark is disabled while mixed-device safety is hardened',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_deep_benchmark_disabled_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await (db.update(db.aiModelLibrary)
            ..where((t) => t.modelId.equals('gemma-4-e2b-it-litert-lm')))
          .write(
        const AiModelLibraryCompanion(
          expectedSizeBytes: Value(2583085056),
          installState: Value(AiModelInstallState.ready),
          installedPath: Value('/tmp/gemma-4-E2B-it.litertlm'),
        ),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        manualLocalModelDetector: (model) async {
          if (model.modelId == 'gemma-3-1b-it-litert-lm') {
            return '/tmp/gemma3-1b-it-int4.litertlm';
          }
          return null;
        },
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await expectLater(
        manager.runDeepBenchmarkNow(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('LiteRT-LM deep benchmark stays disabled'),
          ),
        ),
      );

      expect(engine.benchmarkRuntimeProfiles, isEmpty);
    });

    test('clearAcceleratorLock unloads runtimes before probe-only rerun',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_clear_accelerator_lock_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 5, 12),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();
      await manager.clearAcceleratorLock();

      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      final selection = await repository.getSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
      );
      expect(selection, isNotNull);
      expect(selection!.selectedBackend, AiBackendType.androidLiteRtLm.value);
      expect(selection.calibrationState, AiCalibrationState.ready.value);
      expect(engine.lastProbeBackendType, AiBackendType.androidLiteRtLm);
    });

    test('setManualOverride unloads runtimes before warming chosen backend',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_manual_override_switch_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 5, 12),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );
      await repository.upsertProfile(
        AiRuntimeProfilesCompanion.insert(
          deviceKey: manager.deviceKey,
          modelId: 'gemma-4-e2b-it-litert-lm',
          appRuntimeVersion: aiRuntimeCalibrationVersion,
          osVersion: manager.osVersion,
          backendType: AiBackendType.androidLiteRtLm.value,
          available: const Value(true),
          compatible: const Value(true),
          successful: const Value(true),
          loadMs: const Value(100),
          promptMs: const Value(1000),
          firstTokenMs: const Value(500),
          decodeMsPerToken: const Value(12.0),
          realisticCaseMs: const Value(1600),
          memoryMb: const Value(2400),
          score: const Value(4),
          runtimeExecutor: const Value('gpu'),
          runtimeProfile: const Value('standard;litert_executor=gpu'),
          requestedRuntimeExecutor: const Value('gpu'),
          actualRuntimeExecutor: const Value('gpu'),
        ),
      );

      await manager.initialize();
      await manager.setManualOverride(AiBackendType.androidLiteRtLm);

      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      expect(engine.lastWarmBackendType, AiBackendType.androidLiteRtLm);
    });

    test('switchActiveModel unloads runtimes before warming the target model',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_switch_active_model_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      final basePath =
          '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma3-1b-it-int4.litertlm';
      final proPath =
          '${tempDir.path}${Platform.pathSeparator}models${Platform.pathSeparator}gemma-4-E2B-it.litertlm';
      await _writeTinyTestModelFile(File(basePath));
      await _writeTinyTestModelFile(File(proPath));
      await repository.setActiveModel('gemma-3-1b-it-litert-lm');
      await repository.setModelInstalled(
        modelId: 'gemma-3-1b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: basePath,
        installedAt: DateTime(2026, 5, 5, 12),
      );
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: proPath,
        installedAt: DateTime(2026, 5, 5, 12),
      );

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();
      await manager.switchActiveModel('gemma-4-e2b-it-litert-lm');

      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-4-e2b-it-litert-lm');
    });

    test('installModel downloads Gemma 3 LiteRT-LM into app storage', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_gemma3_litert_local_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: _RetryingLocalModelEngine(),
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.installModel('gemma-3-1b-it-litert-lm');

      final model = await repository.getModelById('gemma-3-1b-it-litert-lm');
      expect(model, isNotNull);
      expect(model!.installSource, AiModelInstallSource.appManagedDownload);
      expect(model.installState, AiModelInstallState.ready);
      expect(model.installedPath, isNotNull);
      expect(
        model.installedPath!,
        endsWith('${Platform.pathSeparator}gemma3-1b-it-int4.litertlm'),
      );
    });

    test('initialize repairs an incompatible saved backend for LiteRT-LM',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_repair_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        selectedBackend: AiBackendType.llamaCpu,
        rankedBackends: const <AiBackendType>[AiBackendType.llamaCpu],
        selectionReason: 'Stale CPU selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );

      await manager.initialize();

      final selection = await repository.getSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
      );

      expect(selection, isNotNull);
      expect(selection!.selectedBackend, AiBackendType.androidLiteRtLm.value);
      expect(selection.rankedBackendsJson, '["android_litert_lm"]');
      expect(
        selection.selectionReason,
        'Repaired incompatible saved backend selection.',
      );
    });

    test('processChat routes the active LiteRT-LM model through LiteRT',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_chat_route_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()..localModelAvailable = true;
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await repository.upsertSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        selectedBackend: AiBackendType.llamaCpu,
        rankedBackends: const <AiBackendType>[AiBackendType.llamaCpu],
        selectionReason: 'Stale CPU selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );

      await manager.initialize();
      final reply = await manager.processChat('hello');

      expect(reply, 'chat-ok');
      expect(
        engine.lastProcessChatBackendType,
        AiBackendType.androidLiteRtLm,
      );
      expect(engine.lastProcessChatModelFileName, 'gemma-4-E2B-it.litertlm');
      expect(engine.lastProcessChatRuntimeProfile,
          contains('litert_executor=cpu'));
    });

    test(
        'probe-only calibration persists the actual LiteRT executor when runtime falls back from cpu to gpu',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_actual_executor_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..probeResultsByRuntimeProfile['standard;litert_executor=cpu'] =
            <String, dynamic>{
          'available': true,
          'compatible': true,
          'successful': false,
          'selectedRuntimeBackend': 'gpu',
        };
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.runCalibration(
        trigger: AiCalibrationTrigger.manualRerun,
        targetModelId: 'gemma-4-e2b-it-litert-lm',
        probeOnly: true,
      );

      final selection = await repository.getSelection(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
      );

      expect(selection, isNotNull);
      expect(selection!.selectedBackend, AiBackendType.androidLiteRtLm.value);
      expect(selection.selectedRuntimeExecutor, 'gpu');

      final reply = await manager.processChat('hello');
      expect(reply, 'chat-ok');
      expect(engine.lastProcessChatRuntimeProfile,
          contains('litert_executor=gpu'));
    });

    test(
        'probe-only calibration switches the active model to bundled GGUF after a hard LiteRT engine creation failure',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_probe_block_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..probeResultsByRuntimeProfile['standard;litert_executor=cpu'] =
            <String, dynamic>{
          'available': true,
          'compatible': true,
          'successful': false,
          'stage': 'model_load',
          'error': 'Engine creation failed for text=cpu vision=none.',
          'selectedRuntimeBackend': 'cpu',
        };
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.runCalibration(
        trigger: AiCalibrationTrigger.manualRerun,
        targetModelId: 'gemma-4-e2b-it-litert-lm',
        probeOnly: true,
      );

      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-4-e2b-it-q4_k_m');

      final reply = await manager.processChat('hello');
      expect(reply, 'chat-ok');
      expect(engine.processChatCalls, 1);
      expect(
        engine.processChatBackendHistory,
        <AiBackendType?>[AiBackendType.llamaCpu],
      );
      expect(engine.lastProcessChatModelFileName, aiGemma4GgufModelName);
    });

    test(
        'hard LiteRT engine creation failures switch to bundled GGUF for the next chat attempt',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_chat_block_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processChatErrorByBackend[AiBackendType.androidLiteRtLm] =
            StateError('Engine creation failed for text=cpu vision=none.');
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();

      await expectLater(
        manager.processChat('hello'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Engine creation failed for text=cpu vision=none.'),
          ),
        ),
      );
      expect(engine.processChatCalls, 1);
      expect(
        engine.processChatBackendHistory,
        <AiBackendType?>[AiBackendType.androidLiteRtLm],
      );
      final activeModel = await repository.getActiveModel();
      expect(activeModel, isNotNull);
      expect(activeModel!.modelId, 'gemma-4-e2b-it-q4_k_m');

      final reply = await manager.processChat('hello again');
      expect(reply, 'chat-ok');
      expect(engine.processChatCalls, 2);
      expect(
        engine.processChatBackendHistory,
        <AiBackendType?>[
          AiBackendType.androidLiteRtLm,
          AiBackendType.llamaCpu,
        ],
      );
      expect(engine.lastProcessChatModelFileName, aiGemma4GgufModelName);
    });

    test(
        'processChat enters a short runtime rest after repeated native session failures',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_chat_rest_after_native_failures_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processChatError = StateError('Failed to create LiteRT-LM session.');
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();

      await expectLater(
          manager.processChat('hello'), throwsA(isA<StateError>()));
      await expectLater(
          manager.processChat('hello again'), throwsA(isA<StateError>()));
      await Future<void>.delayed(Duration.zero);

      expect(manager.currentRuntimeControlStatus.runtimeResting, isTrue);
      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      await expectLater(
        manager.processChat('third'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('short reset'),
          ),
        ),
      );
      expect(engine.processChatCalls, 2);
    });

    test('processNote returns runtime resting after repeated timeout failures',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_note_rest_after_timeouts_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResult = AiProcessResult.failure(
          stage: 'timeout',
          error: 'Watchdog timeout forced failure.',
        );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();

      final first = await manager.processNote('one');
      final second = await manager.processNote('two');
      await Future<void>.delayed(Duration.zero);
      final third = await manager.processNote('three');

      expect(first.stage, 'timeout');
      expect(second.stage, 'timeout');
      expect(manager.currentRuntimeControlStatus.runtimeResting, isTrue);
      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      expect(third.stage, 'runtime_resting');
      expect(third.error, contains('short reset'));
      expect(engine.processNoteCalls, 2);
    });

    test(
        'processNote rests the runtime immediately after a timeout that did not stop cleanly',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_note_rest_after_stuck_timeout_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResult = AiProcessResult.failure(
          stage: 'timeout',
          error:
              'AI note processing timed out and cancellation did not finish.',
        );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();

      final first = await manager.processNote('one');
      await Future<void>.delayed(Duration.zero);
      final second = await manager.processNote('two');

      expect(first.stage, 'timeout');
      expect(manager.currentRuntimeControlStatus.runtimeResting, isTrue);
      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      expect(second.stage, 'runtime_resting');
      expect(second.error, contains('short reset'));
      expect(engine.processNoteCalls, 1);
    });

    test(
        'processNote returns runtime resting after repeated completed note failures with empty output',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_note_rest_after_empty_completed_results_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResult = AiProcessResult.fromActionExtractionResponse(
          '{"stage":"completed","suggestions":[]}',
        );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();

      final first = await manager.processNote('one');
      final second = await manager.processNote('two');
      await Future<void>.delayed(Duration.zero);
      final third = await manager.processNote('three');

      expect(first.stage, 'completed');
      expect(first.isSuccess, isFalse);
      expect(second.stage, 'completed');
      expect(second.isSuccess, isFalse);
      expect(manager.currentRuntimeControlStatus.runtimeResting, isTrue);
      expect(engine.unloadCurrentModelCalls, greaterThanOrEqualTo(1));
      expect(third.stage, 'runtime_resting');
      expect(third.error, contains('short reset'));
      expect(engine.processNoteCalls, 2);
    });

    test(
        'processNote does not enter runtime resting after one compact action-extract completed failure',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_note_rest_after_compact_action_extract_failure_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResults.addAll(<AiProcessResult>[
          AiProcessResult.fromActionExtractionResponse(
            '{"stage":"completed","suggestions":[{"type":"task","text":"Call Sara"}]}',
          ),
          AiProcessResult.success(refinedText: 'Recovered note'),
        ]);
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();

      final first = await manager.processNote('one');
      final second = await manager.processNote('two');

      expect(first.stage, 'completed');
      expect(first.isSuccess, isFalse);
      expect(manager.currentRuntimeControlStatus.runtimeResting, isFalse);
      expect(engine.unloadCurrentModelCalls, 0);
      expect(second.stage, 'completed');
      expect(second.isSuccess, isTrue);
      expect(engine.processNoteCalls, 2);
    });

    test(
        'processNote does not enter runtime resting after repeated recoverable compact action-extract results',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_note_recoverable_compact_action_extract_results_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 5, 4, 19),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResults.addAll(<AiProcessResult>[
          AiProcessResult.fromActionExtractionResponse(
            '{"stage":"completed","suggestions":[{"type":"task","text":"Call Sara"}]}',
          ),
          AiProcessResult.fromActionExtractionResponse(
            '{"stage":"completed","suggestions":[{"type":"task","text":"Email Omar"}]}',
          ),
          AiProcessResult.success(refinedText: 'Recovered note'),
        ]);
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
      );

      await manager.initialize();

      final first = await manager.processNote('one');
      final second = await manager.processNote('two');
      final third = await manager.processNote('three');

      expect(first.stage, 'completed');
      expect(first.isSuccess, isFalse);
      expect(second.stage, 'completed');
      expect(second.isSuccess, isFalse);
      expect(manager.currentRuntimeControlStatus.runtimeResting, isFalse);
      expect(engine.unloadCurrentModelCalls, 0);
      expect(third.stage, 'completed');
      expect(third.isSuccess, isTrue);
      expect(engine.processNoteCalls, 3);
    });
  });

  group('AiRuntimeRepository note route policy', () {
    test('reads the latest matching persisted vision probe record', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);

      await repository.recordEvent(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-litert-lm',
        backendType: AiBackendType.androidLiteRtLm,
        eventType: 'vision_probe_failed',
        details: jsonEncode(<String, Object?>{
          'runtimeCompatibilityVersion': aiRuntimeCompatibilityVersion,
          'selectedBackend': AiBackendType.androidLiteRtLm.value,
          'selectedRuntimeExecutor': 'cpu',
          'runtimeProfile': 'standard;litert_executor=cpu',
          'passed': false,
          'failureClass': 'answer_mismatch',
        }),
      );
      await repository.recordEvent(
        deviceKey: 'device',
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

      final probe = await repository.getLatestVisionProbe(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-litert-lm',
        runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
        selectedBackend: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=gpu',
      );

      expect(probe, isNotNull);
      expect(probe!.passed, isTrue);
      expect(probe.selectedRuntimeExecutor, 'gpu');
      expect(probe.runtimeProfile, 'standard;litert_executor=gpu');
    });

    test('reads the latest matching persisted note vision probe record',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);

      await repository.recordEvent(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-litert-lm',
        backendType: AiBackendType.androidLiteRtLm,
        eventType: 'note_vision_probe_failed',
        details: jsonEncode(<String, Object?>{
          'runtimeCompatibilityVersion': aiRuntimeCompatibilityVersion,
          'selectedBackend': AiBackendType.androidLiteRtLm.value,
          'selectedRuntimeExecutor': 'cpu',
          'runtimeProfile': 'background_low_impact;litert_executor=cpu',
          'passed': false,
          'failureClass': 'parse_failure',
        }),
      );
      await repository.recordEvent(
        deviceKey: 'device',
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

      final probe = await repository.getLatestNoteVisionProbe(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-litert-lm',
        runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
        selectedBackend: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'background_low_impact;litert_executor=cpu',
      );

      expect(probe, isNotNull);
      expect(probe!.passed, isTrue);
      expect(probe.selectedRuntimeExecutor, 'gpu');
      expect(probe.runtimeProfile, 'background_low_impact;litert_executor=cpu');
    });

    test('keeps chat selection while a note route override is persisted',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);

      await repository.upsertSelection(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
        selectedBackend: AiBackendType.llamaVulkan,
        rankedBackends: const <AiBackendType>[
          AiBackendType.llamaVulkan,
          AiBackendType.llamaCpu,
        ],
        selectionReason: 'Test selection.',
        calibrationState: AiCalibrationState.ready,
        calibrationVersion: aiRuntimeCalibrationVersion,
        performanceMode: AiPerformanceMode.balanced,
      );
      await repository.setNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
        sourceBackend: AiBackendType.llamaVulkan,
        overrideBackend: AiBackendType.llamaCpu,
        reason: 'Repeated note runtime failures moved note work to CPU.',
      );

      final selection = await repository.getSelection(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
      );
      final policy = await repository.getLatestNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
      );

      expect(selection, isNotNull);
      expect(selection!.selectedBackend, AiBackendType.llamaVulkan.value);
      expect(policy, isNotNull);
      expect(policy!.sourceBackend, AiBackendType.llamaVulkan);
      expect(policy.overrideBackend, AiBackendType.llamaCpu);
    });

    test('clears a persisted note route override with an explicit clear event',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);

      await repository.setNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
        sourceBackend: AiBackendType.llamaVulkan,
        overrideBackend: AiBackendType.llamaCpu,
        reason: 'Repeated note runtime failures moved note work to CPU.',
      );

      final cleared = await repository.clearNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
        reason:
            'Successful benchmark calibration cleared the saved note route override.',
      );
      final policy = await repository.getLatestNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
      );

      expect(cleared, isTrue);
      expect(policy, isNull);
    });

    test('watches note route override changes as a live stream', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      final events = <AiNoteRoutePolicyRecord?>[];
      final subscription = repository
          .watchLatestNoteRoutePolicy(
            deviceKey: 'device',
            modelId: 'gemma-4-e2b-it-q4_k_m',
          )
          .listen(events.add);
      addTearDown(subscription.cancel);

      await pumpEventQueue();
      await repository.setNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
        sourceBackend: AiBackendType.llamaVulkan,
        overrideBackend: AiBackendType.llamaCpu,
        reason: 'Repeated note runtime failures moved note work to CPU.',
      );
      await pumpEventQueue();
      await repository.clearNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
        reason:
            'Successful benchmark calibration cleared the saved note route override.',
      );
      await pumpEventQueue();

      expect(events.first, isNull);
      expect(events[1], isNotNull);
      expect(events[1]!.sourceBackend, AiBackendType.llamaVulkan);
      expect(events[1]!.overrideBackend, AiBackendType.llamaCpu);
      expect(events.last, isNull);
    });

    test('ignores persisted note route payloads with unknown backends',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);

      await db.into(db.aiRuntimeEvents).insert(
            AiRuntimeEventsCompanion.insert(
              deviceKey: 'device',
              modelId: 'gemma-4-e2b-it-q4_k_m',
              eventType: 'note_route_policy_set',
              details:
                  '{"policy":"note_route_override","sourceBackend":"llama_vulcan","overrideBackend":"llama_cpu","reason":"bad backend key"}',
              backendType: const Value('llama_cpu'),
            ),
          );

      final policy = await repository.getLatestNoteRoutePolicy(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-q4_k_m',
      );

      expect(policy, isNull);
    });
  });

  group('AiRuntimeRepository runtime profile identity', () {
    test('keeps distinct LiteRT rows for CPU and GPU executor variants',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);

      await repository.upsertProfile(
        AiRuntimeProfilesCompanion.insert(
          deviceKey: 'device',
          modelId: 'gemma-4-e2b-it-litert-lm',
          appRuntimeVersion: aiRuntimeCalibrationVersion,
          osVersion: 'android-test',
          backendType: AiBackendType.androidLiteRtLm.value,
          runtimeExecutor: const Value('cpu'),
          runtimeProfile: const Value('standard;litert_executor=cpu'),
          requestedRuntimeExecutor: const Value('cpu'),
          actualRuntimeExecutor: const Value('cpu'),
        ),
      );
      await repository.upsertProfile(
        AiRuntimeProfilesCompanion.insert(
          deviceKey: 'device',
          modelId: 'gemma-4-e2b-it-litert-lm',
          appRuntimeVersion: aiRuntimeCalibrationVersion,
          osVersion: 'android-test',
          backendType: AiBackendType.androidLiteRtLm.value,
          runtimeExecutor: const Value('gpu'),
          runtimeProfile: const Value('standard;litert_executor=gpu'),
          requestedRuntimeExecutor: const Value('gpu'),
          actualRuntimeExecutor: const Value('gpu'),
        ),
      );

      final profiles = await repository.getProfiles(
        deviceKey: 'device',
        modelId: 'gemma-4-e2b-it-litert-lm',
      );

      expect(profiles, hasLength(2));
      expect(
        profiles.map((profile) => profile.runtimeExecutor).toSet(),
        {'cpu', 'gpu'},
      );
    });

    test(
        'setActiveModel rejects a missing model without clearing the active one',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);

      final before = await repository.getActiveModel();
      expect(before, isNotNull);

      expect(
        () => repository.setActiveModel('missing-model-id'),
        throwsStateError,
      );

      final after = await repository.getActiveModel();
      expect(after, isNotNull);
      expect(after!.modelId, before!.modelId);
    });
  });

  group('AiRuntimeManager vision probe', () {
    test('runVisionProbeForActiveModel persists a matching passing probe',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_vision_probe_pass_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 6, 1, 23),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..multimodalChatChunks.add('brain');
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
          'supportsMultimodalSymbols': true,
          'visionProbePassed': false,
        },
        isAndroidRuntimeOverride: true,
        visionProbeRequestBuilderOverride: _visionProbeRequestForTesting,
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

      final result = await manager.runVisionProbeForActiveModel();
      final persisted = await repository.getLatestVisionProbe(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
        selectedBackend: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'standard;litert_executor=gpu',
      );

      expect(result.passed, isTrue);
      expect(result.failureClass, isNull);
      expect(engine.lastMultimodalChatRequest, isNotNull);
      expect(engine.lastMultimodalChatRequest!.images, hasLength(1));
      expect(engine.lastProcessMultimodalChatRuntimeProfile,
          'standard;litert_executor=gpu');
      expect(persisted, isNotNull);
      expect(persisted!.passed, isTrue);
      expect(persisted.selectedRuntimeExecutor, 'gpu');
      expect(persisted.runtimeProfile, 'standard;litert_executor=gpu');
    });

    test('runNoteVisionProbeForActiveModel persists a matching passing probe',
        () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'mindflow_runtime_litert_note_vision_probe_pass_',
      );
      _mockPathProvider(tempDir.path);
      addTearDown(() async {
        _clearMockPathProvider();
        await _cleanupTempDir(tempDir);
      });

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await _seedBundledModelsForTesting(db, repository);
      await repository.setModelInstalled(
        modelId: 'gemma-4-e2b-it-litert-lm',
        installState: AiModelInstallState.ready,
        installedPath: '/tmp/gemma-4-E2B-it.litertlm',
        installedAt: DateTime(2026, 6, 1, 23),
      );
      await repository.setActiveModel('gemma-4-e2b-it-litert-lm');

      final engine = _RetryingLocalModelEngine()
        ..localModelAvailable = true
        ..processNoteResult = AiProcessResult.success(
          refinedText: 'Brain icon on a dark background.',
          refinedTitle: 'Vision Probe Note',
        );
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: _RecordingManagedModelDownloader(),
        modelFileMatcherOverride: (filePath, expectedSize) async =>
            File(filePath).existsSync(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
          'supportsMultimodalSymbols': true,
          'visionProbePassed': false,
        },
        isAndroidRuntimeOverride: true,
        visionProbeRequestBuilderOverride: _visionProbeRequestForTesting,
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

      final result = await manager.runNoteVisionProbeForActiveModel();
      final persisted = await repository.getLatestNoteVisionProbe(
        deviceKey: manager.deviceKey,
        modelId: 'gemma-4-e2b-it-litert-lm',
        runtimeCompatibilityVersion: aiRuntimeCompatibilityVersion,
        selectedBackend: AiBackendType.androidLiteRtLm,
        runtimeProfile: 'background_low_impact;litert_executor=cpu',
      );

      expect(result.passed, isTrue);
      expect(result.failureClass, isNull);
      expect(engine.multimodalNoteCallCount, greaterThanOrEqualTo(1));
      expect(engine.lastMultimodalNoteRequest, isNotNull);
      expect(engine.lastMultimodalNoteRequest!.images, hasLength(1));
      final payload = jsonDecode(engine.lastMultimodalNoteRequest!.textPayload)
          as Map<String, dynamic>;
      expect(payload['note_intent_class'], 'passive_note');
      expect(payload['note_source_mode'], 'image_only');
      expect(
        payload['input_text'],
        contains('main icon category'),
      );
      expect(
        engine.lastProcessMultimodalNoteRuntimeProfile,
        'background_low_impact;litert_executor=cpu',
      );
      expect(persisted, isNotNull);
      expect(persisted!.passed, isTrue);
      expect(persisted.selectedRuntimeExecutor, 'gpu');
      expect(
        persisted.runtimeProfile,
        'background_low_impact;litert_executor=cpu',
      );
    });
  });
}

AiRuntimeSelectionRecord _runtimeSelection({
  required AiBackendType selectedBackend,
  AiLiteRtExecutorPreference? selectedRuntimeExecutor,
  DateTime? lastBenchAt,
}) {
  return AiRuntimeSelectionRecord(
    id: 1,
    deviceKey: 'device',
    modelId: 'gemma-4-e2b-it-q4_k_m',
    selectedBackend: selectedBackend.value,
    selectedRuntimeExecutor: selectedRuntimeExecutor?.value,
    rankedBackendsJson: '[]',
    selectionReason: 'Test selection.',
    calibrationState: AiCalibrationState.ready.value,
    calibrationVersion: aiRuntimeCalibrationVersion,
    performanceMode: AiPerformanceMode.balanced.value,
    lastBenchAt: lastBenchAt,
    updatedAt: DateTime(2026, 4, 18, 12),
  );
}

AiRuntimeProfileRecord _runtimeProfile({
  required AiBackendType backend,
  String appRuntimeVersion = aiRuntimeCalibrationVersion,
  String osVersion = 'android-test',
  bool available = true,
  bool compatible = true,
  bool successful = false,
  int loadMs = 0,
  int promptMs = 0,
  int firstTokenMs = 0,
  double decodeMsPerToken = 0,
  int realisticCaseMs = 0,
  double score = 0,
  String? failureReason,
  String? runtimeExecutor,
  String? runtimeProfile,
  String? requestedRuntimeExecutor,
  String? actualRuntimeExecutor,
}) {
  return AiRuntimeProfileRecord(
    id: Object.hash(
      backend,
      runtimeExecutor,
      runtimeProfile,
      requestedRuntimeExecutor,
      actualRuntimeExecutor,
    ),
    deviceKey: 'device',
    modelId: 'gemma-4-e2b-it-q4_k_m',
    appRuntimeVersion: appRuntimeVersion,
    osVersion: osVersion,
    backendType: backend.value,
    runtimeExecutor: runtimeExecutor,
    runtimeProfile: runtimeProfile,
    requestedRuntimeExecutor: requestedRuntimeExecutor,
    actualRuntimeExecutor: actualRuntimeExecutor,
    available: available,
    compatible: compatible,
    successful: successful,
    loadMs: loadMs,
    promptMs: promptMs,
    firstTokenMs: firstTokenMs,
    decodeMsPerToken: decodeMsPerToken,
    realisticCaseMs: realisticCaseMs,
    memoryMb: 0,
    stabilityPenalty: 0,
    thermalPenalty: 0,
    score: score,
    failureReason: failureReason,
    lastBenchAt: DateTime(2026, 4, 18, 12),
  );
}

class _RetryingLocalModelEngine implements AiRuntimeEngine {
  bool localModelAvailable = false;
  int ensureModelIsLocalCalls = 0;
  int warmModelCalls = 0;
  int unloadCurrentModelCalls = 0;
  int processChatCalls = 0;
  int processNoteCalls = 0;
  final List<AiBackendType?> processChatBackendHistory = <AiBackendType?>[];
  AiBackendType? lastProcessChatBackendType;
  String? lastProcessChatModelFileName;
  String? lastProcessChatRuntimeProfile;
  AiBackendType? lastProcessNoteBackendType;
  String? lastProcessNoteRuntimeProfile;
  AiBackendType? lastProcessChatStreamBackendType;
  String? lastProcessChatStreamModelFileName;
  AiMultimodalRequest? lastMultimodalChatRequest;
  AiMultimodalRequest? lastMultimodalNoteRequest;
  String? lastProcessMultimodalChatRuntimeProfile;
  String? lastProcessMultimodalNoteRuntimeProfile;
  AiBackendType? lastWarmBackendType;
  String? lastWarmModelFileName;
  AiBackendType? lastProbeBackendType;
  String? lastProbeModelFileName;
  AiBackendType? lastBenchmarkBackendType;
  String? lastBenchmarkModelFileName;
  final List<String?> warmRuntimeProfiles = <String?>[];
  final List<String?> benchmarkRuntimeProfiles = <String?>[];
  final Map<String, Map<String, dynamic>> probeResultsByRuntimeProfile =
      <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> benchmarkResultsByRuntimeProfile =
      <String, Map<String, dynamic>>{};
  Object? processChatError;
  final Map<AiBackendType?, Object?> processChatErrorByBackend =
      <AiBackendType?, Object?>{};
  Object? processMultimodalChatError;
  Object? processNoteError;
  AiProcessResult? processNoteResult;
  final List<AiProcessResult> processNoteResults = <AiProcessResult>[];
  final List<String> multimodalChatChunks = <String>[];
  int multimodalNoteCallCount = 0;

  @override
  Future<String> ensureModelIsLocal(String modelFileName) async {
    ensureModelIsLocalCalls++;
    if (!localModelAvailable) {
      throw StateError('Local model file not found for test.');
    }
    return '/tmp/$modelFileName';
  }

  @override
  Future<bool> warmModel({
    String modelFileName = 'gemma-4-E2B-it-Q4_K_M.gguf',
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  }) async {
    warmModelCalls++;
    lastWarmModelFileName = modelFileName;
    lastWarmBackendType = backendType;
    warmRuntimeProfiles.add(runtimeProfileOverride);
    return true;
  }

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    processChatCalls++;
    lastProcessChatModelFileName = modelFileName;
    lastProcessChatBackendType = backendType;
    processChatBackendHistory.add(backendType);
    lastProcessChatRuntimeProfile = runtimeProfileOverride;
    final backendError = processChatErrorByBackend[backendType];
    if (backendError != null) {
      throw backendError;
    }
    final error = processChatError;
    if (error != null) {
      throw error;
    }
    return 'chat-ok';
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    lastProcessChatStreamModelFileName = modelFileName;
    lastProcessChatStreamBackendType = backendType;
    yield 'chat-ok';
  }

  @override
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    lastMultimodalChatRequest = request;
    lastProcessMultimodalChatRuntimeProfile = runtimeProfileOverride;
    final error = processMultimodalChatError;
    if (error != null) {
      throw error;
    }
    if (multimodalChatChunks.isEmpty) {
      yield* processChatStream(
        request.textPayload,
        modelFileName: modelFileName,
        backendType: backendType,
        runtimeProfileOverride: runtimeProfileOverride,
      );
      return;
    }
    for (final chunk in multimodalChatChunks) {
      yield chunk;
    }
  }

  @override
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    processNoteCalls++;
    lastProcessNoteBackendType = backendType;
    lastProcessNoteRuntimeProfile = runtimeProfileOverride;
    final error = processNoteError;
    if (error != null) {
      throw error;
    }
    if (processNoteResults.isNotEmpty) {
      return processNoteResults.removeAt(0);
    }
    return processNoteResult ??
        AiProcessResult.failure(stage: 'test', error: 'not used');
  }

  @override
  Future<AiProcessResult> processMultimodalNote(
    AiMultimodalRequest request, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) {
    multimodalNoteCallCount++;
    lastMultimodalNoteRequest = request;
    lastProcessMultimodalNoteRuntimeProfile = runtimeProfileOverride;
    return processNote(
      request.textPayload,
      fallbackCommandIntent: fallbackCommandIntent,
      modelFileName: modelFileName,
      backendType: backendType,
      runtimeProfileOverride: runtimeProfileOverride,
      requestTimeout: requestTimeout,
      cancelDrainTimeout: cancelDrainTimeout,
    );
  }

  @override
  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = 'gemma-4-E2B-it-Q4_K_M.gguf',
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  }) async {
    lastProbeModelFileName = modelFileName;
    lastProbeBackendType = backendType;
    final configured = probeResultsByRuntimeProfile[runtimeProfileOverride];
    if (configured != null) {
      return Map<String, dynamic>.from(configured);
    }
    return <String, dynamic>{
      'available': true,
      'compatible': true,
      'successful': false,
      'selectedRuntimeBackend':
          runtimeProfileOverride?.contains('litert_executor=cpu') == true
              ? 'cpu'
              : 'gpu',
    };
  }

  @override
  Future<Map<String, dynamic>> benchmarkBackend({
    String modelFileName = 'gemma-4-E2B-it-Q4_K_M.gguf',
    required AiBackendType backendType,
    String operationMode = 'chat',
    required String prompt,
    required int maxGenTokens,
    String? runtimeProfileOverride,
  }) async {
    lastBenchmarkModelFileName = modelFileName;
    lastBenchmarkBackendType = backendType;
    benchmarkRuntimeProfiles.add(runtimeProfileOverride);
    final configured = benchmarkResultsByRuntimeProfile[runtimeProfileOverride];
    if (configured != null) {
      return Map<String, dynamic>.from(configured);
    }
    final executor =
        runtimeProfileOverride?.contains('litert_executor=cpu') == true
            ? 'cpu'
            : runtimeProfileOverride?.contains('litert_executor=gpu') == true
                ? 'gpu'
                : 'gpu';
    return <String, dynamic>{
      'success': true,
      'elapsedMs': executor == 'cpu' ? 21 : 12,
      'promptMs': executor == 'cpu' ? 21 : 12,
      'firstTokenMs': executor == 'cpu' ? 11 : 6,
      'decodeMsPerToken': executor == 'cpu' ? 2.0 : 1.0,
      'generatedTokens': 4,
      'totalMs': executor == 'cpu' ? 21 : 12,
      'selectedRuntimeBackend': executor,
    };
  }

  @override
  Future<bool> removeLocalModelCopy(String modelFileName) async {
    return true;
  }

  @override
  Future<bool> setRuntimeProfile(String runtimeProfile) async {
    return true;
  }

  @override
  Future<void> unloadCurrentModel() async {
    unloadCurrentModelCalls++;
  }
}

class _ThrowingManagedModelDownloader implements AiManagedModelDownloader {
  int calls = 0;

  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) async {
    calls++;
    throw StateError(
      'No download source is configured for this test build.',
    );
  }
}

class _RecordingManagedModelDownloader implements AiManagedModelDownloader {
  int calls = 0;

  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) async {
    calls++;
    if (onProgress != null && model.expectedSizeBytes > 0) {
      await onProgress(
        downloadedBytes: model.expectedSizeBytes,
        totalBytes: model.expectedSizeBytes,
      );
    }
    final file = File(targetPath);
    await _writeTinyTestModelFile(file);
    return targetPath;
  }
}

class _ProgressReportingManagedModelDownloader
    implements AiManagedModelDownloader {
  _ProgressReportingManagedModelDownloader({
    required this.partialBytes,
  });

  final int partialBytes;

  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) async {
    if (onProgress != null) {
      await onProgress(
        downloadedBytes: partialBytes,
        totalBytes: model.expectedSizeBytes,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 40));

    final file = File(targetPath);
    await _writeTinyTestModelFile(file);
    return targetPath;
  }
}

class _FakeAndroidManagedModelDownloadBridge
    extends AndroidManagedModelDownloadBridge {
  _FakeAndroidManagedModelDownloadBridge({
    this.queryResult,
  }) : super(supportsPlatformOverride: true);

  int enqueueCalls = 0;
  int cancelCalls = 0;
  int queryCalls = 0;
  bool? lastAllowMetered;
  final AndroidManagedModelDownloadStatus? queryResult;

  @override
  Future<AndroidManagedModelDownloadEnqueueResult?> enqueueDownload({
    required String modelId,
    required String displayName,
    required String downloadUrl,
    required String fileName,
    required bool allowMetered,
  }) async {
    enqueueCalls++;
    lastAllowMetered = allowMetered;
    return AndroidManagedModelDownloadEnqueueResult(
      downloadId: 41,
      stagingPath: '/tmp/$fileName.download',
    );
  }

  @override
  Future<AndroidManagedModelDownloadStatus?> queryDownload(
      int downloadId) async {
    queryCalls++;
    return queryResult;
  }

  @override
  Future<void> cancelDownload({
    required int downloadId,
    String? stagingPath,
  }) async {
    cancelCalls++;
  }

  @override
  Future<void> deleteStagingArtifact(String stagingPath) async {}
}

class _RecordingManagedModelArtifactVerifier
    extends ManagedModelArtifactVerifier {
  final Set<String> _verifiedPaths = <String>{};
  int verificationCalls = 0;
  int hashCalls = 0;

  @override
  Future<VerifiedManagedModelArtifact> verify({
    required ManagedModelArtifactSpec spec,
    required String filePath,
    required List<String> trustedRootPaths,
    bool reuseCachedVerification = true,
    bool deleteInvalidArtifact = false,
  }) async {
    verificationCalls++;
    final canonicalPath =
        (await File(filePath).resolveSymbolicLinks()).toLowerCase();
    final usedCache =
        reuseCachedVerification && _verifiedPaths.contains(canonicalPath);
    if (!usedCache) {
      hashCalls++;
      _verifiedPaths.add(canonicalPath);
    }
    return VerifiedManagedModelArtifact(
      sha256: requireManagedModelSha256(spec.checksum),
      sizeBytes: spec.expectedSizeBytes,
      modifiedMilliseconds: 0,
      usedCachedVerification: usedCache,
    );
  }
}

Future<void> _cleanupTempDir(Directory tempDir) async {
  for (var attempt = 0; attempt < 3; attempt++) {
    if (!tempDir.existsSync()) {
      return;
    }
    try {
      await tempDir.delete(recursive: true);
      return;
    } on FileSystemException {
      await Future<void>.delayed(Duration(milliseconds: 25 * (attempt + 1)));
    }
  }
}

void _mockPathProvider(String path) {
  _pathProviderPlatformOverride ??= PathProviderPlatform.instance;
  PathProviderPlatform.instance = _FakePathProviderPlatform(path);
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, (call) async {
    if (call.method == 'getApplicationDocumentsDirectory' ||
        call.method == 'getApplicationSupportDirectory' ||
        call.method == 'getApplicationDocumentsPath' ||
        call.method == 'getApplicationSupportPath') {
      return path;
    }
    return null;
  });
}

void _clearMockPathProvider() {
  final original = _pathProviderPlatformOverride;
  if (original != null) {
    PathProviderPlatform.instance = original;
  }
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, null);
}

PathProviderPlatform? _pathProviderPlatformOverride;

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

Future<AiMultimodalRequest> _visionProbeRequestForTesting() async {
  return AiMultimodalRequest(
    textPayload:
        'Answer with exactly one word: brain, house, tree, or car. What is the main icon category in this image?',
    images: <AiImageInput>[
      AiImageInput(
        path: '/tmp/vision_probe.png',
        bytes: Uint8List.fromList(const <int>[137, 80, 78, 71]),
        mimeType: 'image/png',
        width: 96,
        height: 96,
      ),
    ],
  );
}

class _SyntheticModelRepository extends AiRuntimeRepository {
  _SyntheticModelRepository(super.db);
  bool preserveFixture = false;

  @override
  Future<void> ensureBundledModelsSeeded() async {
    if (!preserveFixture) await super.ensureBundledModelsSeeded();
  }
}

class _CountingRealModelVerifier extends ManagedModelArtifactVerifier {
  int stagingHashCount = 0;

  @override
  Future<VerifiedManagedModelArtifact> verify({
    required ManagedModelArtifactSpec spec,
    required String filePath,
    required List<String> trustedRootPaths,
    bool reuseCachedVerification = true,
    bool deleteInvalidArtifact = false,
  }) async {
    final result = await super.verify(
      spec: spec,
      filePath: filePath,
      trustedRootPaths: trustedRootPaths,
      reuseCachedVerification: reuseCachedVerification,
      deleteInvalidArtifact: deleteInvalidArtifact,
    );
    if (filePath.endsWith('.download') && !result.usedCachedVerification) {
      stagingHashCount++;
    }
    return result;
  }
}

class _HeldAdmissionBridge extends _FakeAndroidManagedModelDownloadBridge {
  _HeldAdmissionBridge({this.failFirst = false})
      : super(
            queryResult: const AndroidManagedModelDownloadStatus(
          state: AndroidManagedModelDownloadState.pending,
          downloadedBytes: 0,
          totalBytes: _tinyTestModelBytes,
          localPath: '/tmp/gemma3-1b-it-int4.litertlm.download',
        ));
  final bool failFirst;
  final firstEntered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<AndroidManagedModelDownloadEnqueueResult?> enqueueDownload(
      {required String modelId,
      required String displayName,
      required String downloadUrl,
      required String fileName,
      required bool allowMetered}) async {
    final result = await super.enqueueDownload(
        modelId: modelId,
        displayName: displayName,
        downloadUrl: downloadUrl,
        fileName: fileName,
        allowMetered: allowMetered);
    if (!firstEntered.isCompleted) firstEntered.complete();
    await release.future;
    if (failFirst && enqueueCalls == 1) throw StateError('Queue failed');
    return result;
  }
}
