import 'dart:async';
import 'dart:isolate';
import 'dart:io';
import 'package:mind_flow/ai/ai_diagnostic_metadata.dart';
import 'package:flutter/services.dart';
import 'package:mind_flow/ai/application/ai_model_runtime_policy.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:mind_flow/ai/model_install_source.dart';
import 'package:mind_flow/ai/model_library_catalog.dart';
import 'package:mind_flow/diagnostics/app_diagnostics.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'ai_process_result.dart';
import 'ffi_bridge.dart';

final aiOrchestratorProvider = Provider<AiOrchestrator>((ref) {
  return AiOrchestrator();
});

abstract interface class NoteInference {
  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  });
}

abstract interface class ChatInference {
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  });

  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  });
}

abstract interface class MultimodalChatInference {
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  });
}

abstract interface class MultimodalNoteInference {
  Future<AiProcessResult> processMultimodalNote(
    AiMultimodalRequest request, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  });
}

abstract interface class AiRuntimeEngine
    implements
        NoteInference,
        ChatInference,
        MultimodalChatInference,
        MultimodalNoteInference {
  Future<String> ensureModelIsLocal(String modelFileName);

  Future<bool> removeLocalModelCopy(String modelFileName);

  Future<bool> warmModel({
    String modelFileName = aiActiveModelName,
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  });

  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  });

  Future<Map<String, dynamic>> benchmarkBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String operationMode = 'chat',
    required String prompt,
    required int maxGenTokens,
    String? runtimeProfileOverride,
  });

  Future<bool> setRuntimeProfile(String runtimeProfile);

  Future<void> unloadCurrentModel();
}

enum _AiRequestKind {
  note,
  noteMultimodal,
  chat,
  chatStream,
  chatStreamMultimodal,
  warm,
  probe,
  benchmark,
  setRuntimeProfile,
  unload,
}

List<Map<String, Object?>> _encodeImagesForIsolate(
  List<AiImageInput> images,
) {
  return images
      .map(
        (image) => <String, Object?>{
          'path': image.path,
          'bytes': image.bytes,
          'mimeType': image.mimeType,
          'width': image.width,
          'height': image.height,
        },
      )
      .toList(growable: false);
}

List<AiImageInput> _decodeImagesFromIsolate(Object? rawImages) {
  if (rawImages is! Iterable) {
    return const <AiImageInput>[];
  }
  final decoded = <AiImageInput>[];
  for (final rawImage in rawImages) {
    if (rawImage is! Map) {
      continue;
    }
    final path = rawImage['path']?.toString() ?? '';
    final bytes = rawImage['bytes'];
    final mimeType = rawImage['mimeType']?.toString() ?? 'image/jpeg';
    final width = rawImage['width'];
    final height = rawImage['height'];
    if (path.isEmpty || bytes is! Uint8List) {
      continue;
    }
    decoded.add(
      AiImageInput(
        path: path,
        bytes: bytes,
        mimeType: mimeType,
        width: width is int ? width : 0,
        height: height is int ? height : 0,
      ),
    );
  }
  return decoded;
}

@visibleForTesting
List<Map<String, Object?>> encodeImagesForIsolateForTesting(
  List<AiImageInput> images,
) =>
    _encodeImagesForIsolate(images);

@visibleForTesting
List<AiImageInput> decodeImagesFromIsolateForTesting(Object? rawImages) =>
    _decodeImagesFromIsolate(rawImages);

String _encodeFailurePayload({
  required String stage,
  required String error,
}) {
  return jsonEncode({
    'stage': stage,
    'error': error,
  });
}

const int aiRuntimeProfileTimeoutMinMs = 30000;
const int aiRuntimeProfileTimeoutMaxMs = 480000;

int? encodedAiRuntimeProfileTimeoutMs(Duration? requestTimeout) {
  if (requestTimeout == null) {
    return null;
  }
  return requestTimeout.inMilliseconds.clamp(
    aiRuntimeProfileTimeoutMinMs,
    aiRuntimeProfileTimeoutMaxMs,
  );
}

String buildAiRuntimeProfileWithTimeout({
  required String baseRuntimeProfile,
  Duration? requestTimeout,
}) {
  final segments = baseRuntimeProfile
      .split(';')
      .map((segment) => segment.trim())
      .where((segment) => segment.isNotEmpty)
      .where((segment) => !segment.startsWith('litert_timeout_ms='))
      .toList(growable: true);
  final encodedTimeoutMs = encodedAiRuntimeProfileTimeoutMs(requestTimeout);
  if (encodedTimeoutMs != null) {
    segments.add('litert_timeout_ms=$encodedTimeoutMs');
  }
  return segments.join(';');
}

class AiOrchestrator implements AiRuntimeEngine {
  static final AiOrchestrator _instance = AiOrchestrator._internal();
  static const MethodChannel _bundledModelAssetChannel =
      MethodChannel('mindflow/bundled_model_assets');
  factory AiOrchestrator() => _instance;
  factory AiOrchestrator.detached({
    String debugLabel = 'background',
    String runtimeProfile = 'standard',
  }) =>
      AiOrchestrator._internal(
        debugLabel: debugLabel,
        runtimeProfile: runtimeProfile,
      );

  AiOrchestrator._internal({
    String debugLabel = 'primary',
    String runtimeProfile = 'standard',
  })  : _debugLabel = debugLabel,
        _runtimeProfile = runtimeProfile;

  final String _debugLabel;
  final String _runtimeProfile;

  bool _isIsolateInitialized = false;
  Isolate? _aiIsolate;
  SendPort? _sendPort;
  Completer<void>? _initCompleter;

  Timer? _idleTimer;
  static const _idleTimeout = Duration(minutes: 10);
  static const _defaultRequestTimeout = Duration(minutes: 2);
  static const _largeModelThresholdBytes = 2 * 1024 * 1024 * 1024;
  static const _veryLargeModelThresholdBytes = 3 * 1024 * 1024 * 1024;
  bool _isBusy = false;
  final Map<String, Future<String>> _localModelPreparationFutures =
      <String, Future<String>>{};

  static const _defaultCancelDrainTimeout = Duration(seconds: 20);

  Future<Duration> _timeoutForModelPath(
    String modelPath,
    _AiRequestKind requestKind,
  ) async {
    int modelSizeBytes = 0;
    try {
      modelSizeBytes = await File(modelPath).length();
    } catch (_) {
      return _defaultRequestTimeout;
    }

    if (modelSizeBytes >= _veryLargeModelThresholdBytes) {
      switch (requestKind) {
        case _AiRequestKind.note:
          return const Duration(minutes: 8);
        case _AiRequestKind.chat:
        case _AiRequestKind.chatStream:
          return const Duration(minutes: 6);
        case _AiRequestKind.benchmark:
          return const Duration(minutes: 8);
        case _AiRequestKind.warm:
          return const Duration(minutes: 4);
        default:
          return _defaultRequestTimeout;
      }
    }

    if (modelSizeBytes >= _largeModelThresholdBytes) {
      switch (requestKind) {
        case _AiRequestKind.note:
        case _AiRequestKind.chat:
        case _AiRequestKind.chatStream:
          return const Duration(minutes: 4);
        case _AiRequestKind.benchmark:
          return const Duration(minutes: 5);
        case _AiRequestKind.warm:
          return const Duration(minutes: 3);
        default:
          return _defaultRequestTimeout;
      }
    }

    return _defaultRequestTimeout;
  }

  Future<void> initialize() async {
    if (_isIsolateInitialized && _sendPort != null) return;
    if (_initCompleter != null && !_initCompleter!.isCompleted) {
      return _initCompleter!.future;
    }

    _initCompleter = Completer<void>();
    _isIsolateInitialized = true;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'initialize_start',
        data: <String, Object?>{
          'label': _debugLabel,
          'runtimeProfile': _runtimeProfile,
        },
      ),
    );

    debugPrint("[ORCHESTRATOR][$_debugLabel] Spawning AI Isolate...");
    final receivePort = ReceivePort();
    _aiIsolate = await Isolate.spawn(
      _aiIsolateEntryPoint,
      receivePort.sendPort,
      debugName: "AiEngineIsolate",
    );

    receivePort.listen((message) {
      if (message is SendPort) {
        _sendPort = message;
        _initCompleter!.complete();
        debugPrint("[ORCHESTRATOR][$_debugLabel] AI Isolate Ready.");
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'initialize_ready',
            data: <String, Object?>{
              'label': _debugLabel,
            },
          ),
        );
      } else if (message == "error") {
        debugPrint("[ORCHESTRATOR][$_debugLabel] AI Isolate reported error.");
        _resetIsolateState(killIsolate: true);
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'isolate_error',
            data: <String, Object?>{
              'label': _debugLabel,
            },
          ),
        );
      }
    }, onDone: () {
      debugPrint("[ORCHESTRATOR][$_debugLabel] AI Isolate terminated.");
      _aiIsolate = null;
      _isIsolateInitialized = false;
      _sendPort = null;
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'isolate_terminated',
          data: <String, Object?>{
            'label': _debugLabel,
          },
        ),
      );
    });

    return _initCompleter!.future;
  }

  void _resetIsolateState({bool killIsolate = false}) {
    if (killIsolate) {
      _aiIsolate?.kill(priority: Isolate.immediate);
    }
    _aiIsolate = null;
    _isIsolateInitialized = false;
    _sendPort = null;
    _initCompleter = null;
  }

  String _buildRequestRuntimeProfile({
    required String baseRuntimeProfile,
    Duration? requestTimeout,
  }) {
    return buildAiRuntimeProfileWithTimeout(
      baseRuntimeProfile: baseRuntimeProfile,
      requestTimeout: requestTimeout,
    );
  }

  Future<void> _cancelActiveWorkAndKillIsolateIfNeeded({
    Future<Object?>? drainFuture,
    Duration cancelDrainTimeout = _defaultCancelDrainTimeout,
  }) async {
    FfiBridge.requestActiveInferenceCancel();
    if (drainFuture != null) {
      try {
        await drainFuture.timeout(cancelDrainTimeout);
        return;
      } on TimeoutException {
        // Fall through to the hard-kill path below.
      } catch (_) {
        return;
      }
    }
    _resetIsolateState(killIsolate: true);
  }

  static void _aiIsolateEntryPoint(SendPort mainSendPort) {
    final isolateReceivePort = ReceivePort();
    mainSendPort.send(isolateReceivePort.sendPort);

    FfiBridge? bridge;

    isolateReceivePort.listen((message) {
      if (message is Map<String, Object?>) {
        final requestKind =
            _AiRequestKind.values.byName(message['kind']! as String);
        final text = (message['text'] as String?) ?? '';
        final modelPath = (message['modelPath'] as String?) ?? '';
        final backendType = (message['backendType'] as String?) ?? 'llama_cpu';
        final operationMode = (message['operationMode'] as String?) ?? 'chat';
        final runtimeProfile =
            (message['runtimeProfile'] as String?) ?? 'standard';
        final maxGenTokens = (message['maxGenTokens'] as int?) ?? 0;
        final images = _decodeImagesFromIsolate(message['images']);
        final replyPort = message['replyPort'] as SendPort;

        try {
          bridge ??= FfiBridge();
          if (!bridge!.isLoaded) {
            final error =
                bridge!.lastError ?? 'Failed to load native AI library.';
            bridge = null;
            replyPort.send(
              _encodeFailurePayload(stage: 'library_load', error: error),
            );
            return;
          }

          if (!bridge!.isInitialized && !bridge!.init()) {
            final error =
                bridge!.lastError ?? 'Failed to initialize AI bridge.';
            bridge = null;
            replyPort.send(
              _encodeFailurePayload(stage: 'bridge_init', error: error),
            );
            return;
          }

          // Setup native logging in the same directory as the model
          final logDir = p.dirname(modelPath);
          final logPath = p.join(logDir, 'ai_diagnostics.log');
          bridge!.setupLogging(logPath);

          if (requestKind != _AiRequestKind.unload &&
              requestKind != _AiRequestKind.setRuntimeProfile) {
            if (!bridge!.loadModelWithBackend(
              modelPath,
              AiBackendType.fromValue(backendType),
              runtimeProfile: runtimeProfile,
            )) {
              final error = bridge!.lastError ??
                  'Failed to load model at $modelPath. Check ai_diagnostics.log for details.';
              bridge!.dispose();
              bridge = null;
              replyPort.send(
                _encodeFailurePayload(stage: 'model_load', error: error),
              );
              return;
            }
          }

          final result = switch (requestKind) {
            _AiRequestKind.note => bridge!.processNote(text),
            _AiRequestKind.noteMultimodal => bridge!.processMultimodalNote(
                text,
                images,
              ),
            _AiRequestKind.chat => bridge!.processChat(text),
            _AiRequestKind.chatStream => bridge!.processChatStream(
                text,
                onChunk: (chunk) {
                  replyPort.send(<String, Object?>{
                    'type': 'chunk',
                    'text': chunk,
                  });
                },
              ),
            _AiRequestKind.chatStreamMultimodal =>
              bridge!.processMultimodalChatStream(
                text,
                images,
                onChunk: (chunk) {
                  replyPort.send(<String, Object?>{
                    'type': 'chunk',
                    'text': chunk,
                  });
                },
              ),
            _AiRequestKind.warm => jsonEncode(<String, Object?>{
                'success': true,
              }),
            _AiRequestKind.probe => jsonEncode(
                bridge!.probeBackend(
                  modelPath,
                  AiBackendType.fromValue(backendType),
                ),
              ),
            _AiRequestKind.benchmark => jsonEncode(
                bridge!.benchmarkBackend(
                  modelPath: modelPath,
                  backendType: AiBackendType.fromValue(backendType),
                  operationMode: operationMode,
                  prompt: text,
                  maxGenTokens: maxGenTokens,
                  runtimeProfile: runtimeProfile,
                ),
              ),
            _AiRequestKind.setRuntimeProfile => jsonEncode(<String, Object?>{
                'success': bridge!.setRuntimeProfile(runtimeProfile),
              }),
            _AiRequestKind.unload => jsonEncode(<String, Object?>{
                'success': bridge!.unloadModel(),
              }),
          };
          if (requestKind == _AiRequestKind.chatStream ||
              requestKind == _AiRequestKind.chatStreamMultimodal) {
            replyPort.send(<String, Object?>{
              'type': 'done',
              'response': result,
            });
          } else {
            replyPort.send(result);
          }
        } catch (e) {
          bridge?.dispose();
          bridge = null;
          replyPort.send(
            _encodeFailurePayload(
              stage: 'inference_exception',
              error: 'Inference exception: $e',
            ),
          );
        }
      } else if (message == "shutdown") {
        bridge?.dispose();
        Isolate.current.kill();
      }
    });
  }

  // Background isolate worker for copying the heavy model file
  static Future<String> _copyModelInBackground(List<dynamic> args) async {
    final assetData = args[0] as ByteData;
    final localPath = args[1] as String;

    final localFile = File(localPath);
    await Directory(p.dirname(localPath)).create(recursive: true);

    // Write in chunks or directly from buffer (safe since we are off main thread)
    final bytes = assetData.buffer
        .asUint8List(assetData.offsetInBytes, assetData.lengthInBytes);
    await localFile.writeAsBytes(bytes);

    return localPath;
  }

  Future<Map<String, Object?>> _buildModelLogContext({
    required String modelFileName,
    required String modelPath,
    required AiBackendType backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
  }) async {
    final modelFile = File(modelPath);
    final nativeLogPath = p.join(p.dirname(modelPath), 'ai_diagnostics.log');
    final nativeLogFile = File(nativeLogPath);

    var modelExists = false;
    int? modelSizeBytes;
    try {
      modelExists = await modelFile.exists();
      if (modelExists) {
        modelSizeBytes = await modelFile.length();
      }
    } catch (_) {
      modelExists = false;
    }

    var nativeLogExists = false;
    int? nativeLogBytes;
    try {
      nativeLogExists = await nativeLogFile.exists();
      if (nativeLogExists) {
        nativeLogBytes = await nativeLogFile.length();
      }
    } catch (_) {
      nativeLogExists = false;
    }

    return <String, Object?>{
      'backend': backendType.value,
      'modelFileName': modelFileName,
      'runtimeProfile': runtimeProfileOverride ?? _runtimeProfile,
      'modelPath': modelPath,
      'modelExists': modelExists,
      if (modelSizeBytes != null) 'modelSizeBytes': modelSizeBytes,
      'nativeLogPath': nativeLogPath,
      'nativeLogExists': nativeLogExists,
      if (nativeLogBytes != null) 'nativeLogBytes': nativeLogBytes,
      if (requestTimeout != null)
        'requestTimeoutMs': requestTimeout.inMilliseconds,
      if (requestTimeout != null)
        'runtimeProfileTimeoutMs':
            encodedAiRuntimeProfileTimeoutMs(requestTimeout),
    };
  }

  @override
  Future<String> ensureModelIsLocal(String modelFileName) async {
    final inFlight = _localModelPreparationFutures[modelFileName];
    if (inFlight != null) {
      return inFlight;
    }

    final future = _ensureModelIsLocalInternal(modelFileName);
    _localModelPreparationFutures[modelFileName] = future;
    try {
      return await future;
    } finally {
      final current = _localModelPreparationFutures[modelFileName];
      if (identical(current, future)) {
        _localModelPreparationFutures.remove(modelFileName);
      }
    }
  }

  Future<String> _ensureModelIsLocalInternal(String modelFileName) async {
    if (Platform.isWindows) {
      // On Windows development, we use the direct path if it exists
      final devPath = p.join(r'C:\NoteAppProject\assets\models', modelFileName);
      if (await File(devPath).exists()) return devPath;
    }

    final docDir = await getApplicationSupportDirectory();
    final localPath = p.join(docDir.path, 'models', modelFileName);
    final localFile = File(localPath);

    if (await localFile.exists()) {
      final size = await localFile.length();
      final expectedSize = aiModelExpectedSizes[modelFileName];
      if (isAcceptedAiModelSize(
        modelFileName: modelFileName,
        actualSize: size,
      )) {
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'model_local_hit',
            data: <String, Object?>{
              'label': _debugLabel,
              'modelFileName': modelFileName,
              'path': localPath,
              'sizeBytes': size,
            },
          ),
        );
        return localPath;
      } else {
        debugPrint(
          "[ORCHESTRATOR][$_debugLabel] Found corrupted model ($size bytes, expected $expectedSize). Re-copying...",
        );
        await localFile.delete();
      }
    }

    debugPrint(
      "[ORCHESTRATOR][$_debugLabel] Copying $modelFileName to local storage in background...",
    );
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'model_copy_start',
        data: <String, Object?>{
          'label': _debugLabel,
          'modelFileName': modelFileName,
          'path': localPath,
        },
      ),
    );

    final managedDefinition = managedModelDefinitionByFileName(modelFileName);
    if (managedDefinition != null &&
        managedDefinition.installSource != AiModelInstallSource.bundledAsset) {
      throw StateError(
        'Local model file not found for ${managedDefinition.displayName}. '
        'Copy ${managedDefinition.fileName} into ${docDir.path}${Platform.pathSeparator}models and verify it before loading.',
      );
    }

    if (Platform.isAndroid) {
      final copiedPath = await _bundledModelAssetChannel.invokeMethod<String>(
        'copyBundledAssetToFile',
        <String, Object?>{
          'assetPath': 'assets/models/$modelFileName',
          'targetPath': localPath,
        },
      );
      if (copiedPath == null || copiedPath.trim().isEmpty) {
        throw StateError('Android model asset copy returned no local path.');
      }
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'model_copy_done',
          data: <String, Object?>{
            'label': _debugLabel,
            'modelFileName': modelFileName,
            'path': copiedPath,
          },
        ),
      );
      return copiedPath;
    }

    // Non-Android fallback still uses Flutter asset loading.
    final byteData = await rootBundle.load('assets/models/$modelFileName');
    final copiedPath =
        await compute(_copyModelInBackground, [byteData, localPath]);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'model_copy_done',
        data: <String, Object?>{
          'label': _debugLabel,
          'modelFileName': modelFileName,
          'path': copiedPath,
        },
      ),
    );
    return copiedPath;
  }

  @override
  Future<bool> removeLocalModelCopy(String modelFileName) async {
    if (Platform.isWindows) {
      return true;
    }
    final docDir = await getApplicationSupportDirectory();
    final localPath = p.join(docDir.path, 'models', modelFileName);
    final localFile = File(localPath);
    if (!await localFile.exists()) {
      return true;
    }
    await localFile.delete();
    return true;
  }

  @override
  Stream<String> processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) {
    if (!request.hasImages) {
      return processChatStream(
        request.textPayload,
        modelFileName: modelFileName,
        backendType: backendType,
        runtimeProfileOverride: runtimeProfileOverride,
      );
    }
    return _processMultimodalChatStream(
      request,
      modelFileName: modelFileName,
      backendType: backendType,
      runtimeProfileOverride: runtimeProfileOverride,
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
    if (!request.hasImages) {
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

    return _processMultimodalNote(
      request,
      fallbackCommandIntent: fallbackCommandIntent,
      modelFileName: modelFileName,
      backendType: backendType,
      runtimeProfileOverride: runtimeProfileOverride,
      requestTimeout: requestTimeout,
      cancelDrainTimeout: cancelDrainTimeout,
    );
  }

  Future<AiProcessResult> _processMultimodalNote(
    AiMultimodalRequest request, {
    required AiCommandIntent fallbackCommandIntent,
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
    Duration? requestTimeout,
    Duration? cancelDrainTimeout,
  }) async {
    _resetIdleTimer();
    _isBusy = true;
    final watch = Stopwatch()..start();

    try {
      if (_sendPort == null) await initialize();

      final resolvedModelFileName = modelFileName ?? aiActiveModelName;
      final requestedBackendType =
          backendType ?? defaultBackendForModelFileName(resolvedModelFileName);
      final resolvedBackendType = repairBackendForModelFileName(
        modelFileName: resolvedModelFileName,
        currentBackend: requestedBackendType,
      );
      final modelPath = await ensureModelIsLocal(resolvedModelFileName);
      final effectiveRequestTimeout = requestTimeout ??
          await _timeoutForModelPath(
            modelPath,
            _AiRequestKind.noteMultimodal,
          );
      final effectiveCancelDrainTimeout =
          cancelDrainTimeout ?? const Duration(seconds: 30);
      final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
        baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
        requestTimeout: effectiveRequestTimeout,
      );
      final modelLogContext = await _buildModelLogContext(
        modelFileName: resolvedModelFileName,
        modelPath: modelPath,
        backendType: resolvedBackendType,
        runtimeProfileOverride: effectiveRuntimeProfile,
        requestTimeout: effectiveRequestTimeout,
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'process_note_multimodal_start',
          data: <String, Object?>{
            'label': _debugLabel,
            ...modelLogContext,
            'inputChars': request.textPayload.length,
            'imageCount': request.images.length,
          },
        ),
      );
      final replyPort = ReceivePort();

      _sendPort!.send(<String, Object?>{
        'kind': _AiRequestKind.noteMultimodal.name,
        'text': request.textPayload,
        'images': _encodeImagesForIsolate(request.images),
        'modelPath': modelPath,
        'backendType': resolvedBackendType.value,
        'replyPort': replyPort.sendPort,
        'runtimeProfile': effectiveRuntimeProfile,
      });

      final replyFuture = replyPort.first;
      Object? result;
      try {
        result = await replyFuture.timeout(effectiveRequestTimeout);
      } on TimeoutException {
        final cancelRequested = FfiBridge.requestActiveInferenceCancel();
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'process_note_multimodal_timeout_cancel_requested',
            data: <String, Object?>{
              'label': _debugLabel,
              ...modelLogContext,
              'elapsedMs': watch.elapsedMilliseconds,
              'cancelRequested': cancelRequested,
            },
          ),
        );
        try {
          result = await replyFuture.timeout(effectiveCancelDrainTimeout);
        } on TimeoutException {
          _resetIsolateState(killIsolate: true);
          replyPort.close();
          return AiProcessResult.failure(
            stage: 'timeout',
            error:
                'AI note processing timed out and cancellation did not finish.',
          );
        }
      }
      replyPort.close();

      if (result is String) {
        final requestOperationMode = _extractOperationModeFromPayload(
          request.textPayload,
        );
        final aiResult = requestOperationMode == 'extract_actions'
            ? AiProcessResult.fromActionExtractionResponse(
                result,
                fallbackCommandIntent: fallbackCommandIntent,
              )
            : AiProcessResult.fromRawResponse(
                result,
                fallbackCommandIntent: fallbackCommandIntent,
              );
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'process_note_multimodal_done',
            data: <String, Object?>{
              'label': _debugLabel,
              ...modelLogContext,
              'elapsedMs': watch.elapsedMilliseconds,
              'stage': diagnosticAiStage(aiResult.stage),
              'stageChars': aiResult.stage.length,
              'success': aiResult.isSuccess,
              'hasError': aiResult.error != null,
              'errorChars': aiResult.error?.length,
              'refinedTextChars': aiResult.refinedText?.length,
              'suggestionCount': aiResult.suggestions.length,
            },
          ),
        );
        return aiResult;
      }

      return AiProcessResult.failure(
        stage: 'isolate',
        error: 'AI isolate returned an unexpected payload.',
      );
    } catch (e) {
      debugPrint(
        "[ORCHESTRATOR][$_debugLabel] Error processing multimodal note: ${e.runtimeType}",
      );
      FfiBridge.requestActiveInferenceCancel();
      _resetIsolateState(killIsolate: true);
      return AiProcessResult.failure(
        stage: 'orchestrator',
        error: 'AI refinement failed: $e',
      );
    } finally {
      _isBusy = false;
      _resetIdleTimer();
    }
  }

  Stream<String> _processMultimodalChatStream(
    AiMultimodalRequest request, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    _resetIdleTimer();
    _isBusy = true;
    final watch = Stopwatch()..start();

    ReceivePort? replyPort;
    try {
      if (_sendPort == null) await initialize();

      final resolvedModelFileName = modelFileName ?? aiActiveModelName;
      final requestedBackendType =
          backendType ?? defaultBackendForModelFileName(resolvedModelFileName);
      final resolvedBackendType = repairBackendForModelFileName(
        modelFileName: resolvedModelFileName,
        currentBackend: requestedBackendType,
      );
      final modelPath = await ensureModelIsLocal(resolvedModelFileName);
      final requestTimeout = await _timeoutForModelPath(
        modelPath,
        _AiRequestKind.chatStreamMultimodal,
      );
      final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
        baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
        requestTimeout: requestTimeout,
      );
      final modelLogContext = await _buildModelLogContext(
        modelFileName: resolvedModelFileName,
        modelPath: modelPath,
        backendType: resolvedBackendType,
        runtimeProfileOverride: effectiveRuntimeProfile,
        requestTimeout: requestTimeout,
      );
      replyPort = ReceivePort();

      _sendPort!.send(<String, Object?>{
        'kind': _AiRequestKind.chatStreamMultimodal.name,
        'text': request.textPayload,
        'images': _encodeImagesForIsolate(request.images),
        'modelPath': modelPath,
        'backendType': resolvedBackendType.value,
        'replyPort': replyPort.sendPort,
        'runtimeProfile': effectiveRuntimeProfile,
      });

      var yieldedAnyChunk = false;
      await for (final message
          in replyPort.cast<Object?>().timeout(requestTimeout)) {
        if (message is Map<String, Object?>) {
          final type = message['type'] as String?;
          if (type == 'chunk') {
            final chunk = (message['text'] as String?) ?? '';
            if (chunk.isEmpty) {
              continue;
            }
            yieldedAnyChunk = true;
            yield chunk;
            continue;
          }
          if (type == 'done') {
            final response = (message['response'] as String?) ?? '';
            final failurePayload = _decodeFailurePayload(response);
            if (failurePayload != null) {
              throw StateError(
                failurePayload['error']?.toString() ?? 'AI chat failed.',
              );
            }
            if (!yieldedAnyChunk && response.isNotEmpty) {
              yield response;
            }
            unawaited(
              AppDiagnosticsService.instance.logEvent(
                scope: 'ai.orchestrator',
                event: 'process_chat_stream_multimodal_done',
                data: <String, Object?>{
                  'label': _debugLabel,
                  ...modelLogContext,
                  'elapsedMs': watch.elapsedMilliseconds,
                  'yieldedAnyChunk': yieldedAnyChunk,
                  'responseChars': response.length,
                  'imageCount': request.images.length,
                },
              ),
            );
            break;
          }
        } else if (message is String) {
          final failurePayload = _decodeFailurePayload(message);
          if (failurePayload != null) {
            throw StateError(
              failurePayload['error']?.toString() ?? 'AI chat failed.',
            );
          }
          if (!yieldedAnyChunk && message.isNotEmpty) {
            yield message;
          }
          break;
        }
      }
    } catch (e) {
      debugPrint(
        "[ORCHESTRATOR][$_debugLabel] Error streaming multimodal chat: $e",
      );
      await _cancelActiveWorkAndKillIsolateIfNeeded();
      rethrow;
    } finally {
      replyPort?.close();
      _isBusy = false;
      _resetIdleTimer();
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
    _resetIdleTimer();
    _isBusy = true;
    final watch = Stopwatch()..start();

    try {
      if (_sendPort == null) await initialize();

      final resolvedModelFileName = modelFileName ?? aiActiveModelName;
      final requestedBackendType =
          backendType ?? defaultBackendForModelFileName(resolvedModelFileName);
      final resolvedBackendType = repairBackendForModelFileName(
        modelFileName: resolvedModelFileName,
        currentBackend: requestedBackendType,
      );
      final modelPath = await ensureModelIsLocal(resolvedModelFileName);
      final effectiveRequestTimeout = requestTimeout ??
          await _timeoutForModelPath(
            modelPath,
            _AiRequestKind.note,
          );
      final effectiveCancelDrainTimeout =
          cancelDrainTimeout ?? const Duration(seconds: 30);
      final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
        baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
        requestTimeout: effectiveRequestTimeout,
      );
      final modelLogContext = await _buildModelLogContext(
        modelFileName: resolvedModelFileName,
        modelPath: modelPath,
        backendType: resolvedBackendType,
        runtimeProfileOverride: effectiveRuntimeProfile,
        requestTimeout: effectiveRequestTimeout,
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'process_note_start',
          data: <String, Object?>{
            'label': _debugLabel,
            ...modelLogContext,
            'inputChars': text.length,
          },
        ),
      );
      final replyPort = ReceivePort();

      _sendPort!.send(<String, Object?>{
        'kind': _AiRequestKind.note.name,
        'text': text,
        'modelPath': modelPath,
        'backendType': resolvedBackendType.value,
        'replyPort': replyPort.sendPort,
        'runtimeProfile': effectiveRuntimeProfile,
      });

      debugPrint(
        '[ORCHESTRATOR][$_debugLabel] Waiting for AI refinement result...',
      );
      final replyFuture = replyPort.first;
      Object? result;
      try {
        result = await replyFuture.timeout(effectiveRequestTimeout);
      } on TimeoutException {
        final cancelRequested = FfiBridge.requestActiveInferenceCancel();
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'process_note_timeout_cancel_requested',
            data: <String, Object?>{
              'label': _debugLabel,
              ...modelLogContext,
              'elapsedMs': watch.elapsedMilliseconds,
              'cancelRequested': cancelRequested,
            },
          ),
        );
        try {
          result = await replyFuture.timeout(effectiveCancelDrainTimeout);
        } on TimeoutException {
          _resetIsolateState(killIsolate: true);
          replyPort.close();
          return AiProcessResult.failure(
            stage: 'timeout',
            error:
                'AI note processing timed out and cancellation did not finish.',
          );
        }
      }
      replyPort.close();

      debugPrint(
          '[DEBUG] Raw AI response chars: ${result is String ? result.length : 0}');

      if (result is String) {
        final requestOperationMode = _extractOperationModeFromPayload(text);
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'process_note_raw_response',
            data: <String, Object?>{
              'label': _debugLabel,
              ...modelLogContext,
              'elapsedMs': watch.elapsedMilliseconds,
              'rawResponseChars': result.length,
            },
          ),
        );
        final aiResult = requestOperationMode == 'extract_actions'
            ? AiProcessResult.fromActionExtractionResponse(
                result,
                fallbackCommandIntent: fallbackCommandIntent,
              )
            : AiProcessResult.fromRawResponse(
                result,
                fallbackCommandIntent: fallbackCommandIntent,
              );
        debugPrint(
          '[DEBUG] AI Parsed Result: stage=${diagnosticAiStage(aiResult.stage)}, '
          'success=${aiResult.isSuccess}, hasError=${aiResult.error != null}',
        );
        unawaited(
          AppDiagnosticsService.instance.logEvent(
            scope: 'ai.orchestrator',
            event: 'process_note_done',
            data: <String, Object?>{
              'label': _debugLabel,
              ...modelLogContext,
              'elapsedMs': watch.elapsedMilliseconds,
              'stage': diagnosticAiStage(aiResult.stage),
              'stageChars': aiResult.stage.length,
              'success': aiResult.isSuccess,
              'hasError': aiResult.error != null,
              'errorChars': aiResult.error?.length,
              'refinedTextChars': aiResult.refinedText?.length,
              'suggestionCount': aiResult.suggestions.length,
            },
          ),
        );
        return aiResult;
      }

      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'process_note_unexpected_payload',
          data: <String, Object?>{
            'label': _debugLabel,
            'backend': resolvedBackendType.value,
            'modelFileName': resolvedModelFileName,
            'elapsedMs': watch.elapsedMilliseconds,
            'payloadType': result.runtimeType.toString(),
          },
        ),
      );
      return AiProcessResult.failure(
        stage: 'isolate',
        error: 'AI isolate returned an unexpected payload.',
      );
    } catch (e) {
      debugPrint(
          "[ORCHESTRATOR][$_debugLabel] Error processing note: ${e.runtimeType}");
      FfiBridge.requestActiveInferenceCancel();
      _resetIsolateState(killIsolate: true);
      unawaited(
        AppDiagnosticsService.instance.logError(
          scope: 'ai.orchestrator',
          event: 'process_note_error',
          error: e.runtimeType.toString(),
          data: <String, Object?>{
            'label': _debugLabel,
            'elapsedMs': watch.elapsedMilliseconds,
          },
        ),
      );
      return AiProcessResult.failure(
        stage: 'orchestrator',
        error: 'AI refinement failed: $e',
      );
    } finally {
      _isBusy = false;
      _resetIdleTimer();
    }
  }

  static String? _extractOperationModeFromPayload(String requestPayload) {
    try {
      final decoded = jsonDecode(requestPayload);
      if (decoded is Map<String, dynamic>) {
        return decoded['operation_mode']?.toString();
      }
      if (decoded is Map) {
        return decoded['operation_mode']?.toString();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<String> processChat(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async {
    _resetIdleTimer();
    _isBusy = true;
    final watch = Stopwatch()..start();

    try {
      if (_sendPort == null) await initialize();

      final resolvedModelFileName = modelFileName ?? aiActiveModelName;
      final requestedBackendType =
          backendType ?? defaultBackendForModelFileName(resolvedModelFileName);
      final resolvedBackendType = repairBackendForModelFileName(
        modelFileName: resolvedModelFileName,
        currentBackend: requestedBackendType,
      );
      final modelPath = await ensureModelIsLocal(resolvedModelFileName);
      final requestTimeout = await _timeoutForModelPath(
        modelPath,
        _AiRequestKind.chat,
      );
      final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
        baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
        requestTimeout: requestTimeout,
      );
      final modelLogContext = await _buildModelLogContext(
        modelFileName: resolvedModelFileName,
        modelPath: modelPath,
        backendType: resolvedBackendType,
        runtimeProfileOverride: effectiveRuntimeProfile,
        requestTimeout: requestTimeout,
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'process_chat_start',
          data: <String, Object?>{
            'label': _debugLabel,
            ...modelLogContext,
            'promptChars': prompt.length,
          },
        ),
      );
      final replyPort = ReceivePort();

      final replyFuture = replyPort.first;
      _sendPort!.send(<String, Object?>{
        'kind': _AiRequestKind.chat.name,
        'text': prompt,
        'modelPath': modelPath,
        'backendType': resolvedBackendType.value,
        'replyPort': replyPort.sendPort,
        'runtimeProfile': effectiveRuntimeProfile,
      });

      Object? result;
      try {
        result = await replyFuture.timeout(requestTimeout);
      } on TimeoutException {
        await _cancelActiveWorkAndKillIsolateIfNeeded(
          drainFuture: replyFuture,
        );
        rethrow;
      }
      replyPort.close();

      if (result is! String) {
        throw Exception('AI isolate returned an unexpected payload.');
      }
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'process_chat_done',
          data: <String, Object?>{
            'label': _debugLabel,
            ...modelLogContext,
            'elapsedMs': watch.elapsedMilliseconds,
            'responseChars': result.length,
          },
        ),
      );
      return result;
    } catch (e) {
      debugPrint(
          "[ORCHESTRATOR][$_debugLabel] Error processing chat: ${e.runtimeType}");
      FfiBridge.requestActiveInferenceCancel();
      _resetIsolateState(killIsolate: true);
      unawaited(
        AppDiagnosticsService.instance.logError(
          scope: 'ai.orchestrator',
          event: 'process_chat_error',
          error: e.runtimeType.toString(),
          data: <String, Object?>{
            'label': _debugLabel,
            'elapsedMs': watch.elapsedMilliseconds,
          },
        ),
      );
      rethrow;
    } finally {
      _isBusy = false;
      _resetIdleTimer();
    }
  }

  @override
  Stream<String> processChatStream(
    String prompt, {
    String? modelFileName,
    AiBackendType? backendType,
    String? runtimeProfileOverride,
  }) async* {
    _resetIdleTimer();
    _isBusy = true;
    final watch = Stopwatch()..start();

    ReceivePort? replyPort;
    try {
      if (_sendPort == null) await initialize();

      final resolvedModelFileName = modelFileName ?? aiActiveModelName;
      final requestedBackendType =
          backendType ?? defaultBackendForModelFileName(resolvedModelFileName);
      final resolvedBackendType = repairBackendForModelFileName(
        modelFileName: resolvedModelFileName,
        currentBackend: requestedBackendType,
      );
      final modelPath = await ensureModelIsLocal(resolvedModelFileName);
      final requestTimeout = await _timeoutForModelPath(
        modelPath,
        _AiRequestKind.chatStream,
      );
      final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
        baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
        requestTimeout: requestTimeout,
      );
      final modelLogContext = await _buildModelLogContext(
        modelFileName: resolvedModelFileName,
        modelPath: modelPath,
        backendType: resolvedBackendType,
        runtimeProfileOverride: effectiveRuntimeProfile,
        requestTimeout: requestTimeout,
      );
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'process_chat_stream_start',
          data: <String, Object?>{
            'label': _debugLabel,
            ...modelLogContext,
            'promptChars': prompt.length,
          },
        ),
      );
      replyPort = ReceivePort();

      _sendPort!.send(<String, Object?>{
        'kind': _AiRequestKind.chatStream.name,
        'text': prompt,
        'modelPath': modelPath,
        'backendType': resolvedBackendType.value,
        'replyPort': replyPort.sendPort,
        'runtimeProfile': effectiveRuntimeProfile,
      });

      var yieldedAnyChunk = false;
      await for (final message
          in replyPort.cast<Object?>().timeout(requestTimeout)) {
        if (message is Map<String, Object?>) {
          final type = message['type'] as String?;
          if (type == 'chunk') {
            final chunk = (message['text'] as String?) ?? '';
            if (chunk.isEmpty) {
              continue;
            }
            yieldedAnyChunk = true;
            yield chunk;
            continue;
          }
          if (type == 'done') {
            final response = (message['response'] as String?) ?? '';
            final failurePayload = _decodeFailurePayload(response);
            if (failurePayload != null) {
              throw StateError(
                failurePayload['error']?.toString() ?? 'AI chat failed.',
              );
            }
            if (!yieldedAnyChunk && response.isNotEmpty) {
              yield response;
            }
            unawaited(
              AppDiagnosticsService.instance.logEvent(
                scope: 'ai.orchestrator',
                event: 'process_chat_stream_done',
                data: <String, Object?>{
                  'label': _debugLabel,
                  ...modelLogContext,
                  'elapsedMs': watch.elapsedMilliseconds,
                  'yieldedAnyChunk': yieldedAnyChunk,
                  'responseChars': response.length,
                },
              ),
            );
            break;
          }
        } else if (message is String) {
          final failurePayload = _decodeFailurePayload(message);
          if (failurePayload != null) {
            throw StateError(
              failurePayload['error']?.toString() ?? 'AI chat failed.',
            );
          }
          if (!yieldedAnyChunk && message.isNotEmpty) {
            yield message;
          }
          break;
        }
      }
    } catch (e) {
      debugPrint(
          "[ORCHESTRATOR][$_debugLabel] Error streaming chat: ${e.runtimeType}");
      await _cancelActiveWorkAndKillIsolateIfNeeded();
      unawaited(
        AppDiagnosticsService.instance.logError(
          scope: 'ai.orchestrator',
          event: 'process_chat_stream_error',
          error: e.runtimeType.toString(),
          data: <String, Object?>{
            'label': _debugLabel,
            'elapsedMs': watch.elapsedMilliseconds,
          },
        ),
      );
      rethrow;
    } finally {
      replyPort?.close();
      _isBusy = false;
      _resetIdleTimer();
    }
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (_isBusy) return;

    _idleTimer = Timer(_idleTimeout, () {
      debugPrint(
        "[ORCHESTRATOR][$_debugLabel] Idle timeout reached. Shutting down AI engine to save battery.",
      );
      _sendPort?.send("shutdown");
      _resetIsolateState();
    });
  }

  void dispose() {
    _idleTimer?.cancel();
    _sendPort?.send("shutdown");
    _resetIsolateState();
  }

  @override
  Future<bool> warmModel({
    String modelFileName = aiActiveModelName,
    AiBackendType backendType = AiBackendType.llamaCpu,
    String? runtimeProfileOverride,
  }) async {
    final watch = Stopwatch()..start();
    try {
      if (_sendPort == null) await initialize();
      final resolvedBackendType = repairBackendForModelFileName(
        modelFileName: modelFileName,
        currentBackend: backendType,
      );
      final modelPath = await ensureModelIsLocal(modelFileName);
      final requestTimeout = await _timeoutForModelPath(
        modelPath,
        _AiRequestKind.warm,
      );
      final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
        baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
        requestTimeout: requestTimeout,
      );
      final replyPort = ReceivePort();
      final replyFuture = replyPort.first;
      _sendPort!.send(<String, Object?>{
        'kind': _AiRequestKind.warm.name,
        'modelPath': modelPath,
        'backendType': resolvedBackendType.value,
        'replyPort': replyPort.sendPort,
        'runtimeProfile': effectiveRuntimeProfile,
      });
      Object? result;
      try {
        result = await replyFuture.timeout(requestTimeout);
      } on TimeoutException {
        await _cancelActiveWorkAndKillIsolateIfNeeded(
          drainFuture: replyFuture,
        );
        rethrow;
      }
      replyPort.close();
      if (result is! String) {
        return false;
      }
      final decoded = _decodeJsonMap(result);
      unawaited(
        AppDiagnosticsService.instance.logEvent(
          scope: 'ai.orchestrator',
          event: 'warm_model_done',
          data: <String, Object?>{
            'label': _debugLabel,
            'backend': resolvedBackendType.value,
            'modelFileName': modelFileName,
            'elapsedMs': watch.elapsedMilliseconds,
            'success': decoded['success'] == true,
          },
        ),
      );
      return decoded['success'] == true;
    } catch (_) {
      await _cancelActiveWorkAndKillIsolateIfNeeded();
      return false;
    }
  }

  @override
  Future<Map<String, dynamic>> probeBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String? runtimeProfileOverride,
  }) async {
    final watch = Stopwatch()..start();
    if (_sendPort == null) await initialize();
    final resolvedBackendType = repairBackendForModelFileName(
      modelFileName: modelFileName,
      currentBackend: backendType,
    );
    final modelPath = await ensureModelIsLocal(modelFileName);
    final requestTimeout = await _timeoutForModelPath(
      modelPath,
      _AiRequestKind.benchmark,
    );
    final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
      baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
      requestTimeout: requestTimeout,
    );
    final replyPort = ReceivePort();
    final replyFuture = replyPort.first;
    _sendPort!.send(<String, Object?>{
      'kind': _AiRequestKind.probe.name,
      'modelPath': modelPath,
      'backendType': resolvedBackendType.value,
      'replyPort': replyPort.sendPort,
      'runtimeProfile': effectiveRuntimeProfile,
    });
    Object? result;
    try {
      result = await replyFuture.timeout(requestTimeout);
    } on TimeoutException {
      await _cancelActiveWorkAndKillIsolateIfNeeded(
        drainFuture: replyFuture,
      );
      rethrow;
    }
    replyPort.close();
    if (result is! String) {
      return <String, dynamic>{
        'success': false,
        'error': 'Unexpected isolate payload.',
      };
    }
    final decoded = _decodeJsonMap(result);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'probe_backend_done',
        data: <String, Object?>{
          'label': _debugLabel,
          'backend': resolvedBackendType.value,
          'modelFileName': modelFileName,
          'elapsedMs': watch.elapsedMilliseconds,
          'result': decoded,
        },
      ),
    );
    return decoded;
  }

  @override
  Future<Map<String, dynamic>> benchmarkBackend({
    String modelFileName = aiActiveModelName,
    required AiBackendType backendType,
    String operationMode = 'chat',
    required String prompt,
    required int maxGenTokens,
    String? runtimeProfileOverride,
  }) async {
    final watch = Stopwatch()..start();
    if (_sendPort == null) await initialize();
    final resolvedBackendType = repairBackendForModelFileName(
      modelFileName: modelFileName,
      currentBackend: backendType,
    );
    final modelPath = await ensureModelIsLocal(modelFileName);
    final requestTimeout = await _timeoutForModelPath(
      modelPath,
      _AiRequestKind.benchmark,
    );
    final effectiveRuntimeProfile = _buildRequestRuntimeProfile(
      baseRuntimeProfile: runtimeProfileOverride ?? _runtimeProfile,
      requestTimeout: requestTimeout,
    );
    final modelLogContext = await _buildModelLogContext(
      modelFileName: modelFileName,
      modelPath: modelPath,
      backendType: resolvedBackendType,
      runtimeProfileOverride: effectiveRuntimeProfile,
      requestTimeout: requestTimeout,
    );
    final replyPort = ReceivePort();
    final replyFuture = replyPort.first;
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'benchmark_backend_start',
        data: <String, Object?>{
          'label': _debugLabel,
          ...modelLogContext,
          'operationMode': operationMode,
          'promptChars': prompt.length,
          'maxGenTokens': maxGenTokens,
        },
      ),
    );
    _sendPort!.send(<String, Object?>{
      'kind': _AiRequestKind.benchmark.name,
      'text': prompt,
      'modelPath': modelPath,
      'backendType': resolvedBackendType.value,
      'operationMode': operationMode,
      'maxGenTokens': maxGenTokens,
      'replyPort': replyPort.sendPort,
      'runtimeProfile': effectiveRuntimeProfile,
    });
    Object? result;
    try {
      result = await replyFuture.timeout(requestTimeout);
    } on TimeoutException {
      await _cancelActiveWorkAndKillIsolateIfNeeded(
        drainFuture: replyFuture,
      );
      rethrow;
    }
    replyPort.close();
    if (result is! String) {
      return <String, dynamic>{
        'success': false,
        'error': 'Unexpected isolate payload.',
      };
    }
    final decoded = _decodeJsonMap(result);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'benchmark_backend_done',
        data: <String, Object?>{
          'label': _debugLabel,
          ...modelLogContext,
          'elapsedMs': watch.elapsedMilliseconds,
          'operationMode': operationMode,
          'promptChars': prompt.length,
          'maxGenTokens': maxGenTokens,
          'result': decoded,
        },
      ),
    );
    return decoded;
  }

  @override
  Future<bool> setRuntimeProfile(String runtimeProfile) async {
    if (_sendPort == null) await initialize();
    final replyPort = ReceivePort();
    _sendPort!.send(<String, Object?>{
      'kind': _AiRequestKind.setRuntimeProfile.name,
      'replyPort': replyPort.sendPort,
      'runtimeProfile': runtimeProfile,
    });
    final result = await replyPort.first.timeout(const Duration(minutes: 2));
    replyPort.close();
    if (result is! String) {
      return false;
    }
    final decoded = _decodeJsonMap(result);
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'runtime_profile_set',
        data: <String, Object?>{
          'label': _debugLabel,
          'runtimeProfile': runtimeProfile,
          'success': decoded['success'] == true,
        },
      ),
    );
    return decoded['success'] == true;
  }

  @override
  Future<void> unloadCurrentModel() async {
    if (_sendPort == null) {
      return;
    }
    final replyPort = ReceivePort();
    final replyFuture = replyPort.first;
    FfiBridge.requestActiveInferenceCancel();
    _sendPort!.send(<String, Object?>{
      'kind': _AiRequestKind.unload.name,
      'replyPort': replyPort.sendPort,
    });
    try {
      await replyFuture.timeout(_defaultCancelDrainTimeout);
    } on TimeoutException {
      await _cancelActiveWorkAndKillIsolateIfNeeded(
        drainFuture: replyFuture,
      );
    }
    replyPort.close();
    unawaited(
      AppDiagnosticsService.instance.logEvent(
        scope: 'ai.orchestrator',
        event: 'unload_current_model',
        data: <String, Object?>{
          'label': _debugLabel,
        },
      ),
    );
  }

  Map<String, dynamic> _decodeJsonMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Fall through to error payload.
    }
    return <String, dynamic>{
      'success': false,
      'error': raw,
    };
  }

  Map<String, dynamic>? _decodeFailurePayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && decoded['error'] is String) {
        return decoded;
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
