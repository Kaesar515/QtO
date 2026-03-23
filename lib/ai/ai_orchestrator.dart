import 'dart:async';
import 'dart:isolate';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:mind_flow/ai/model_catalog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:mind_flow/ai/domain/entities/ai_command_intent.dart';
import 'ai_process_result.dart';
import 'ffi_bridge.dart';

final aiOrchestratorProvider = Provider<AiOrchestrator>((ref) {
  return AiOrchestrator();
});

abstract interface class ChatInference {
  Future<String> processChat(
    String prompt, {
    String modelFileName,
  });
}

enum _AiRequestKind {
  note,
  chat,
}

String _encodeFailurePayload({
  required String stage,
  required String error,
}) {
  return jsonEncode({
    'stage': stage,
    'error': error,
  });
}

class AiOrchestrator implements ChatInference {
  static final AiOrchestrator _instance = AiOrchestrator._internal();
  factory AiOrchestrator() => _instance;
  AiOrchestrator._internal();

  bool _isIsolateInitialized = false;
  SendPort? _sendPort;
  Completer<void>? _initCompleter;

  Timer? _idleTimer;
  static const _idleTimeout = Duration(minutes: 10);
  bool _isBusy = false;

  Future<void> initialize() async {
    if (_isIsolateInitialized && _sendPort != null) return;
    if (_initCompleter != null && !_initCompleter!.isCompleted) {
      return _initCompleter!.future;
    }

    _initCompleter = Completer<void>();
    _isIsolateInitialized = true;

    debugPrint("[ORCHESTRATOR] Spawning AI Isolate...");
    final receivePort = ReceivePort();
    await Isolate.spawn(_aiIsolateEntryPoint, receivePort.sendPort,
        debugName: "AiEngineIsolate");

    receivePort.listen((message) {
      if (message is SendPort) {
        _sendPort = message;
        _initCompleter!.complete();
        debugPrint("[ORCHESTRATOR] AI Isolate Ready.");
      } else if (message == "error") {
        debugPrint("[ORCHESTRATOR] AI Isolate reported error.");
        _isIsolateInitialized = false;
        _sendPort = null;
      }
    }, onDone: () {
      debugPrint("[ORCHESTRATOR] AI Isolate terminated.");
      _isIsolateInitialized = false;
      _sendPort = null;
    });

    return _initCompleter!.future;
  }

  static void _aiIsolateEntryPoint(SendPort mainSendPort) {
    final isolateReceivePort = ReceivePort();
    mainSendPort.send(isolateReceivePort.sendPort);

    FfiBridge? bridge;

    isolateReceivePort.listen((message) {
      if (message is List) {
        final requestKind = _AiRequestKind.values.byName(message[0] as String);
        final text = message[1] as String;
        final modelPath = message[2] as String;
        final replyPort = message[3] as SendPort;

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
            final error = bridge!.lastError ?? 'Failed to initialize AI bridge.';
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

          if (!bridge!.loadModel(modelPath)) {
            final error = bridge!.lastError ??
                'Failed to load model at $modelPath. Check ai_diagnostics.log for details.';
            bridge!.dispose();
            bridge = null;
            replyPort.send(
              _encodeFailurePayload(stage: 'model_load', error: error),
            );
            return;
          }

          final result = switch (requestKind) {
            _AiRequestKind.note => bridge!.processNote(text),
            _AiRequestKind.chat => bridge!.processChat(text),
          };
          replyPort.send(result);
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

  Future<String> _ensureModelIsLocal(String modelFileName) async {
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
      if (expectedSize == null || size == expectedSize) {
        return localPath;
      } else {
        debugPrint(
          "[ORCHESTRATOR] Found corrupted model ($size bytes, expected $expectedSize). Re-copying...",
        );
        await localFile.delete();
      }
    }

    debugPrint(
        "[ORCHESTRATOR] Copying $modelFileName to local storage in background...");

    // Load asset on main thread (fast memory mapping)
    final byteData = await rootBundle.load('assets/models/$modelFileName');

    // Offload the heavy file write to prevent UI freeze
    return await compute(_copyModelInBackground, [byteData, localPath]);
  }

  Future<AiProcessResult> processNote(
    String text, {
    AiCommandIntent fallbackCommandIntent = AiCommandIntent.none,
    String modelFileName = aiActiveModelName,
  }) async {
    _resetIdleTimer();
    _isBusy = true;

    try {
      if (_sendPort == null) await initialize();

      final modelPath = await _ensureModelIsLocal(modelFileName);
      final replyPort = ReceivePort();

      _sendPort!.send([
        _AiRequestKind.note.name,
        text,
        modelPath,
        replyPort.sendPort,
      ]);

      debugPrint('[ORCHESTRATOR] Waiting for AI refinement result...');
      final result = await replyPort.first.timeout(const Duration(minutes: 2));
      replyPort.close();

      debugPrint('[DEBUG] Raw AI Response: "$result"');

      if (result is String) {
        final aiResult = AiProcessResult.fromRawResponse(
          result,
          fallbackCommandIntent: fallbackCommandIntent,
        );
        debugPrint(
          '[DEBUG] AI Parsed Result: stage=${aiResult.stage}, '
          'success=${aiResult.isSuccess}, error=${aiResult.error}',
        );
        return aiResult;
      }

      return AiProcessResult.failure(
        stage: 'isolate',
        error: 'AI isolate returned an unexpected payload.',
      );
    } catch (e) {
      debugPrint("[ORCHESTRATOR] Error processing note: $e");
      // Recover isolate state if it crashed
      _isIsolateInitialized = false;
      _sendPort = null;
      _initCompleter = null;
      return AiProcessResult.failure(
        stage: 'orchestrator',
        error: 'AI refinement failed: $e',
      );
    } finally {
      _isBusy = false;
      _resetIdleTimer();
    }
  }

  @override
  Future<String> processChat(
    String prompt, {
    String modelFileName = aiActiveModelName,
  }) async {
    _resetIdleTimer();
    _isBusy = true;

    try {
      if (_sendPort == null) await initialize();

      final modelPath = await _ensureModelIsLocal(modelFileName);
      final replyPort = ReceivePort();

      _sendPort!.send([
        _AiRequestKind.chat.name,
        prompt,
        modelPath,
        replyPort.sendPort,
      ]);

      final result = await replyPort.first.timeout(const Duration(minutes: 2));
      replyPort.close();

      if (result is! String) {
        throw Exception('AI isolate returned an unexpected payload.');
      }
      return result;
    } catch (e) {
      debugPrint("[ORCHESTRATOR] Error processing chat: $e");
      _isIsolateInitialized = false;
      _sendPort = null;
      _initCompleter = null;
      rethrow;
    } finally {
      _isBusy = false;
      _resetIdleTimer();
    }
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (_isBusy) return;

    _idleTimer = Timer(_idleTimeout, () {
      debugPrint(
          "[ORCHESTRATOR] Idle timeout reached. Shutting down AI engine to save battery.");
      _sendPort?.send("shutdown");
      _isIsolateInitialized = false;
      _sendPort = null;
      _initCompleter = null;
    });
  }

  void dispose() {
    _idleTimer?.cancel();
    _sendPort?.send("shutdown");
  }
}
