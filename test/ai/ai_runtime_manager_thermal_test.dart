import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_model_download_manager.dart';
import 'package:mind_flow/ai/ai_orchestrator.dart';
import 'package:mind_flow/ai/ai_process_result.dart';
import 'package:mind_flow/ai/application/ai_runtime_manager.dart';
import 'package:mind_flow/ai/application/ai_thermal_guard.dart';
import 'package:mind_flow/ai/application/ai_thermal_policy.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/entities/ai_litert_executor_preference.dart';
import 'package:mind_flow/database/ai_runtime_repository.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/platform/thermal_guard_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiRuntimeManager thermal guard', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('mindflow_thermal_test_');
      Directory('${tempDir.path}\\diagnostics').createSync(recursive: true);
      _mockPathProvider(tempDir.path);
    });

    tearDown(() async {
      _clearMockPathProvider();
      await _cleanupTempDir(tempDir);
    });

    test('forces LiteRT chat onto CPU while the device is warm', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await repository.ensureBundledModelsSeeded();

      final thermalService = _FakeThermalGuardService(
        initialSnapshot: const DeviceThermalSnapshot(
          level: DeviceThermalLevel.normal,
          source: 'android',
          supportsNativeThermal: true,
        ),
      );
      final thermalGuard = AiThermalGuard(
        service: thermalService,
        policy: const AiThermalPolicy(),
      );
      addTearDown(thermalGuard.dispose);

      final engine = _RecordingRuntimeEngine();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: const _FakeManagedModelDownloader(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
        thermalGuard: thermalGuard,
        readThermalOverrideEnabled: () => false,
      );

      await manager.initialize();
      await manager.setLiteRtExecutorPreference(AiLiteRtExecutorPreference.gpu);

      thermalService.emit(
        const DeviceThermalSnapshot(
          level: DeviceThermalLevel.warm,
          batteryTempC: 41.4,
          source: 'android',
          supportsNativeThermal: true,
        ),
      );
      await pumpEventQueue();

      await manager.processChat('hello');

      expect(engine.lastProcessChatRuntimeProfile, isNotNull);
      expect(engine.lastProcessChatBackendType, isNotNull);
      expect(
        engine.lastProcessChatBackendType,
        isNot(
          anyOf(
            equals(AiBackendType.llamaVulkan),
            equals(AiBackendType.androidQnnNpu),
          ),
        ),
      );
    });

    test('blocks manual benchmark when the device is warm', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = AiRuntimeRepository(db);
      await repository.ensureBundledModelsSeeded();

      final thermalGuard = AiThermalGuard(
        service: _FakeThermalGuardService(
          initialSnapshot: const DeviceThermalSnapshot(
            level: DeviceThermalLevel.warm,
            batteryTempC: 41.2,
            source: 'android',
            supportsNativeThermal: true,
          ),
        ),
        policy: const AiThermalPolicy(),
      );
      addTearDown(thermalGuard.dispose);

      final engine = _RecordingRuntimeEngine();
      final manager = AiRuntimeManager(
        repository: repository,
        orchestrator: engine,
        managedModelDownloader: const _FakeManagedModelDownloader(),
        nativeRuntimeInfoOverride: const <String, Object?>{
          'supportsLiteRtLmRuntime': true,
        },
        isAndroidRuntimeOverride: true,
        thermalGuard: thermalGuard,
        readThermalOverrideEnabled: () => false,
      );

      await manager.initialize();

      await expectLater(
        manager.runSpeedBenchmarkNow(),
        throwsA(
          isA<AiThermalBlockedException>().having(
            (error) => error.message,
            'message',
            contains('benchmark'),
          ),
        ),
      );
      expect(engine.benchmarkCalls, 0);
    });
  });
}

class _RecordingRuntimeEngine implements AiRuntimeEngine {
  String? lastProcessChatRuntimeProfile;
  AiBackendType? lastProcessChatBackendType;
  int benchmarkCalls = 0;

  @override
  Future<String> ensureModelIsLocal(String modelFileName) async {
    return '/tmp/$modelFileName';
  }

  @override
  Future<Map<String, dynamic>> benchmarkBackend({
    String modelFileName = '',
    required AiBackendType backendType,
    String operationMode = 'chat',
    required String prompt,
    required int maxGenTokens,
    String? runtimeProfileOverride,
  }) async {
    benchmarkCalls += 1;
    return <String, dynamic>{
      'success': true,
      'elapsedMs': 10,
      'promptMs': 10,
      'firstTokenMs': 5,
      'decodeMsPerToken': 1.0,
      'generatedTokens': 4,
      'totalMs': 10,
      'selectedRuntimeBackend': 'cpu',
    };
  }

  @override
  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = '',
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  }) async {
    return <String, dynamic>{
      'available': true,
      'compatible': true,
      'successful': false,
      'selectedRuntimeBackend': 'cpu',
    };
  }

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    lastProcessChatRuntimeProfile = runtimeProfileOverride;
    lastProcessChatBackendType = backendType;
    return 'chat-ok';
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {}

  @override
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) {
    return processChatStream(
      request.textPayload,
      modelFileName: modelFileName,
      backendType: backendType,
      runtimeProfileOverride: runtimeProfileOverride,
    );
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
    return AiProcessResult.success(
      refinedText: text,
      refinedTitle: 'test',
      rawResponse: '{}',
    );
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
  Future<bool> removeLocalModelCopy(String modelFileName) async => true;

  @override
  Future<bool> setRuntimeProfile(String runtimeProfile) async => true;

  @override
  Future<void> unloadCurrentModel() async {}

  @override
  Future<bool> warmModel({
    String modelFileName = '',
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  }) async {
    return true;
  }
}

class _FakeManagedModelDownloader implements AiManagedModelDownloader {
  const _FakeManagedModelDownloader();

  @override
  Future<String> downloadModel({
    required AiManagedModel model,
    required String targetPath,
    AiManagedModelDownloadProgressCallback? onProgress,
  }) async {
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    final writer = await file.open(mode: FileMode.writeOnly);
    try {
      if (model.expectedSizeBytes > 0) {
        await writer.truncate(model.expectedSizeBytes);
      } else {
        await writer.writeFrom(const <int>[1, 2, 3, 4]);
      }
      await writer.flush();
    } finally {
      await writer.close();
    }
    return targetPath;
  }
}

class _FakeThermalGuardService extends ThermalGuardService {
  _FakeThermalGuardService({required DeviceThermalSnapshot initialSnapshot})
      : _snapshot = initialSnapshot;

  final _controller = StreamController<DeviceThermalSnapshot>.broadcast();
  DeviceThermalSnapshot _snapshot;

  @override
  Future<DeviceThermalSnapshot> getSnapshot() async => _snapshot;

  @override
  Stream<DeviceThermalSnapshot> watch() async* {
    yield _snapshot;
    yield* _controller.stream;
  }

  void emit(DeviceThermalSnapshot snapshot) {
    _snapshot = snapshot;
    _controller.add(snapshot);
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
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
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, (call) async {
        if (call.method == 'getApplicationDocumentsDirectory' ||
            call.method == 'getApplicationSupportDirectory') {
          return path;
        }
        return null;
      });
}

void _clearMockPathProvider() {
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, null);
}
