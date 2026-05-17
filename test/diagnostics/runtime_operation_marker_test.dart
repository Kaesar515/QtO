import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dangerous operation marker survives until recovered on next startup',
      () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'mindflow_runtime_marker_test_',
    );
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    final diagnostics = AppDiagnosticsService.instance;
    _resetDiagnosticsContext(diagnostics);
    diagnostics.setDeviceContext(const <String, Object?>{
      'processSessionId': 'session-a',
      'processId': 111,
      'model': 'SM-S908B',
    });

    await diagnostics.beginDangerousOperation(
      operation: 'runtime.quick_benchmark',
      scope: 'ai.runtime',
      data: const <String, Object?>{
        'backend': 'android_litert_lm',
        'kind': 'quick_benchmark',
      },
    );

    final recovered = await diagnostics.recoverUnfinishedDangerousOperation();

    expect(recovered, isNotNull);
    expect(recovered!['operation'], 'runtime.quick_benchmark');
    expect(recovered['scope'], 'ai.runtime');
    expect((recovered['data'] as Map<String, Object?>)['kind'],
        'quick_benchmark');
    expect(
      diagnostics.lastRecoveredDangerousOperation?['operation'],
      'runtime.quick_benchmark',
    );

    final recoveredAgain = await diagnostics.recoverUnfinishedDangerousOperation();
    expect(recoveredAgain, isNull);
  });

  test(
      'app session recovery classifies same-process background restart and preserves context',
      () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'mindflow_app_session_marker_test_',
    );
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    final diagnostics = AppDiagnosticsService.instance;
    _resetDiagnosticsContext(diagnostics);
    diagnostics.setDeviceContext(const <String, Object?>{
      'processSessionId': 'session-a',
      'processId': 111,
      'model': 'SM-S908B',
    });
    diagnostics.setAppSessionContext(const <String, Object?>{
      'activeScenarioRunId': 'scenario-run-1',
    });
    await diagnostics.beginDangerousOperation(
      operation: 'runtime.quick_benchmark',
      scope: 'ai.runtime',
    );
    await diagnostics.recordAppSessionSnapshot(
      phase: 'lifecycle',
      data: const <String, Object?>{
        'lastLifecycleState': 'inactive',
        'queueDepth': 2,
        'runtimeResidency': 'loaded',
      },
    );

    diagnostics.setDeviceContext(const <String, Object?>{
      'processSessionId': 'session-b',
      'processId': 111,
      'model': 'SM-S908B',
    });
    final recovered = await diagnostics.recoverPreviousAppSessionSnapshot();

    expect(recovered, isNotNull);
    expect(recovered!['recoveryKind'], 'activity_recreation_same_process');
    final previousSnapshot =
        recovered['previousSnapshot'] as Map<String, Object?>;
    expect(previousSnapshot['lastLifecycleState'], 'inactive');
    expect(previousSnapshot['queueDepth'], 2);
    expect(previousSnapshot['runtimeResidency'], 'loaded');
    expect(previousSnapshot['activeScenarioRunId'], 'scenario-run-1');
    expect(
      previousSnapshot['activeDangerousOperation'],
      'runtime.quick_benchmark',
    );
  });

  test('app session recovery preserves hidden background drain truth', () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'mindflow_app_session_hidden_drain_test_',
    );
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    final diagnostics = AppDiagnosticsService.instance;
    _resetDiagnosticsContext(diagnostics);
    diagnostics.setDeviceContext(const <String, Object?>{
      'processSessionId': 'session-a',
      'processId': 111,
      'model': 'SM-S908B',
    });
    diagnostics.setAppSessionContext(const <String, Object?>{
      'hiddenBackgroundDrainActive': true,
      'hiddenBackgroundDrainReason': 'app_hidden',
      'hiddenBackgroundDrainStartedAt': '2026-05-14T15:39:00.000000',
      'hiddenBackgroundDrainStopReason': 'memory_pressure',
      'hiddenBackgroundDrainStoppedAt': '2026-05-14T15:39:30.000000',
    });
    await diagnostics.recordAppSessionSnapshot(
      phase: 'background_drain_stopped',
      data: const <String, Object?>{
        'lastLifecycleState': 'hidden',
        'queueDepth': 1,
      },
    );

    diagnostics.setDeviceContext(const <String, Object?>{
      'processSessionId': 'session-b',
      'processId': 222,
      'model': 'SM-S908B',
    });
    final recovered = await diagnostics.recoverPreviousAppSessionSnapshot();

    expect(recovered, isNotNull);
    final previousSnapshot =
        recovered!['previousSnapshot'] as Map<String, Object?>;
    expect(previousSnapshot['hiddenBackgroundDrainActive'], isTrue);
    expect(previousSnapshot['hiddenBackgroundDrainReason'], 'app_hidden');
    expect(
      previousSnapshot['hiddenBackgroundDrainStopReason'],
      'memory_pressure',
    );
    expect(
      previousSnapshot['hiddenBackgroundDrainStoppedAt'],
      '2026-05-14T15:39:30.000000',
    );
  });

  test('app session recovery classifies process restart when pid changes',
      () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'mindflow_app_session_restart_test_',
    );
    _mockPathProvider(tempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    final diagnostics = AppDiagnosticsService.instance;
    _resetDiagnosticsContext(diagnostics);
    diagnostics.setDeviceContext(const <String, Object?>{
      'processSessionId': 'session-a',
      'processId': 111,
      'model': 'SM-S908B',
    });
    await diagnostics.recordAppSessionSnapshot(
      phase: 'startup',
      data: const <String, Object?>{
        'queueDepth': 0,
      },
    );

    diagnostics.setDeviceContext(const <String, Object?>{
      'processSessionId': 'session-c',
      'processId': 222,
      'model': 'SM-S908B',
    });
    final recovered = await diagnostics.recoverPreviousAppSessionSnapshot();

    expect(recovered, isNotNull);
    expect(recovered!['recoveryKind'], 'process_restart');
    expect(
      (recovered['previousSnapshot'] as Map<String, Object?>)['processId'],
      111,
    );
  });

  test('diagnostics recreates the log file after a previous temp support directory disappears',
      () async {
    final firstTempDir = Directory.systemTemp.createTempSync(
      'mindflow_runtime_marker_test_a_',
    );
    final secondTempDir = Directory.systemTemp.createTempSync(
      'mindflow_runtime_marker_test_b_',
    );
    _mockPathProvider(firstTempDir.path);
    addTearDown(() async {
      _clearMockPathProvider();
      if (firstTempDir.existsSync()) {
        await firstTempDir.delete(recursive: true);
      }
      if (secondTempDir.existsSync()) {
        await secondTempDir.delete(recursive: true);
      }
    });

    final diagnostics = AppDiagnosticsService.instance;
    _resetDiagnosticsContext(diagnostics);

    final firstPath = await diagnostics.getCurrentLogPath();
    expect(firstPath, contains(firstTempDir.path));

    await firstTempDir.delete(recursive: true);
    _mockPathProvider(secondTempDir.path);

    final secondPath = await diagnostics.getCurrentLogPath();
    expect(secondPath, contains(secondTempDir.path));

    await diagnostics.logEvent(
      scope: 'diagnostics',
      event: 'recreated_after_deleted_temp_dir',
    );

    expect(File(secondPath).existsSync(), isTrue);
  });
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

void _resetDiagnosticsContext(AppDiagnosticsService diagnostics) {
  diagnostics.clearAppSessionContextKeys(const <String>[
    'activeScenarioRunId',
    'activeScenarioMode',
    'activeDangerousOperation',
    'activeDangerousOperationScope',
    'activeDangerousOperationData',
  ]);
  diagnostics.setUiContext(const <String, Object?>{});
  diagnostics.setDeviceContext(const <String, Object?>{});
}
