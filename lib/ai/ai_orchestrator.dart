import 'dart:async';
import 'dart:isolate';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'ffi_bridge.dart';

final aiOrchestratorProvider = Provider<AiOrchestrator>((ref) {
  return AiOrchestrator();
});

class AiOrchestrator {
  static final AiOrchestrator _instance = AiOrchestrator._internal();
  factory AiOrchestrator() => _instance;
  AiOrchestrator._internal();

  bool _isIsolateInitialized = false;
  SendPort? _sendPort;
  Completer<void>? _initCompleter;
  
  Timer? _idleTimer;
  static const _idleTimeout = Duration(minutes: 2);
  bool _isBusy = false;

  Future<void> initialize() async {
    if (_isIsolateInitialized && _sendPort != null) return;
    if (_initCompleter != null && !_initCompleter!.isCompleted) return _initCompleter!.future;
    
    _initCompleter = Completer<void>();
    _isIsolateInitialized = true;

    print("[ORCHESTRATOR] Spawning AI Isolate...");
    final receivePort = ReceivePort();
    await Isolate.spawn(_aiIsolateEntryPoint, receivePort.sendPort, debugName: "AiEngineIsolate");

    receivePort.listen((message) {
      if (message is SendPort) {
        _sendPort = message;
        _initCompleter!.complete();
        print("[ORCHESTRATOR] AI Isolate Ready.");
      } else if (message == "error") {
        print("[ORCHESTRATOR] AI Isolate reported error.");
        _isIsolateInitialized = false;
        _sendPort = null;
      }
    }, onDone: () {
      print("[ORCHESTRATOR] AI Isolate terminated.");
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
        final text = message[0] as String;
        final modelPath = message[1] as String;
        final replyPort = message[2] as SendPort;

        try {
          bridge ??= FfiBridge()..init();
          if (!bridge!.loadModel(modelPath)) {
            replyPort.send('{"error": "Failed to load model at $modelPath"}');
            return;
          }
          
          final result = bridge!.processNote(text);
          replyPort.send(result);
        } catch (e) {
          replyPort.send('{"error": "Inference exception: $e"}');
        }
      } else if (message == "shutdown") {
        bridge?.dispose();
        Isolate.current.kill();
      }
    });
  }

  Future<String> _ensureModelIsLocal(String modelFileName) async {
    if (Platform.isWindows) {
      // On Windows development, we use the direct path if it exists
      final devPath = p.join(r'd:\NoteAppProject\assets\models', modelFileName);
      if (await File(devPath).exists()) return devPath;
    }

    final docDir = await getApplicationSupportDirectory();
    final localPath = p.join(docDir.path, 'models', modelFileName);
    final localFile = File(localPath);

    if (await localFile.exists()) {
      return localPath;
    }

    print("[ORCHESTRATOR] Copying $modelFileName to local storage...");
    await Directory(p.dirname(localPath)).create(recursive: true);
    
    final byteData = await rootBundle.load('assets/models/$modelFileName');
    final bytes = byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
    await localFile.writeAsBytes(bytes);
    
    return localPath;
  }

  Future<Map<String, String>> processNote(String text) async {
    _resetIdleTimer();
    _isBusy = true;
    
    try {
      if (_sendPort == null) await initialize();
      
      final modelPath = await _ensureModelIsLocal('Qwen3.5-0.8B-Q4_K_M.gguf');
      final replyPort = ReceivePort();
      
      _sendPort!.send([text, modelPath, replyPort.sendPort]);
      
      final result = await replyPort.first.timeout(const Duration(seconds: 30));
      replyPort.close();

      print('[DEBUG] Raw AI Response: "$result"');
      
      if (result is String) {
        // Pre-process response to handle literal newlines inside JSON strings
        final sanitized = result.replaceAll('\n', '\\n').replaceAll('\r', '\\r').trim();
        print('[DEBUG] Sanitized AI Response: "$sanitized"');
        
        try {
          final decoded = jsonDecode(sanitized);
          print('[DEBUG] Decoded JSON: $decoded');
          if (decoded is Map) {
            final title = decoded['title']?.toString() ?? '';
            final cleaned = decoded['cleaned']?.toString() ?? text;
            print('[DEBUG] Parsed Title: "$title", Cleaned: "$cleaned"');
            return {
              'title': title,
              'cleaned': cleaned,
            };
          }
        } catch (e) {
          print('[DEBUG] JSON Decode Error: $e. Fallback to raw string.');
          return {'title': 'Note', 'cleaned': result};
        }
      }
      return {'title': 'Note', 'cleaned': result.toString()};
    } catch (e) {
      print("[ORCHESTRATOR] Error: $e");
      return {'title': 'Error', 'cleaned': 'AI Refinement failed: $e'};
    } finally {
      _isBusy = false;
      _resetIdleTimer();
    }
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (_isBusy) return;
    
    _idleTimer = Timer(_idleTimeout, () {
      print("[ORCHESTRATOR] Idle timeout reached. Shutting down AI engine to save battery.");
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
