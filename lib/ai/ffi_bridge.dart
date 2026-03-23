import 'dart:ffi';
import 'dart:convert';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';

// Native function signatures
typedef AiInitNative = Int32 Function(Pointer<Pointer<Void>> outHandle);
typedef AiInit = int Function(Pointer<Pointer<Void>> outHandle);

typedef AiShutdownNative = Int32 Function(Pointer<Void> handle);
typedef AiShutdown = int Function(Pointer<Void> handle);

typedef AiLoadModelNative = Int32 Function(Pointer<Void> handle, Pointer<Utf8> modelPath);
typedef AiLoadModel = int Function(Pointer<Void> handle, Pointer<Utf8> modelPath);

typedef AiProcessNoteNative = Int32 Function(
  Pointer<Void> handle, 
  Pointer<Utf8> inputText, 
  Pointer<Pointer<Utf8>> outputJson
);
typedef AiProcessNote = int Function(
  Pointer<Void> handle, 
  Pointer<Utf8> inputText, 
  Pointer<Pointer<Utf8>> outputJson
);

typedef AiProcessChatNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> promptText,
  Pointer<Pointer<Utf8>> outputText,
);
typedef AiProcessChat = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> promptText,
  Pointer<Pointer<Utf8>> outputText,
);

typedef AiLastErrorNative = Pointer<Utf8> Function(Pointer<Void> handle);
typedef AiLastError = Pointer<Utf8> Function(Pointer<Void> handle);

typedef AiFreeStringNative = Void Function(Pointer<Utf8> str);
typedef AiFreeString = void Function(Pointer<Utf8> str);

typedef AiSetupLoggingNative = Void Function(Pointer<Utf8> logFilePath);
typedef AiSetupLogging = void Function(Pointer<Utf8> logFilePath);

class FfiBridge {
  late DynamicLibrary _dylib;
  
  late AiInit _aiInit;
  late AiShutdown _aiShutdown;
  late AiLoadModel _aiLoadModel;
  late AiProcessNote _aiProcessNote;
  late AiProcessChat _aiProcessChat;
  late AiLastError _aiLastError;
  late AiFreeString _aiFreeString;
  late AiSetupLogging _aiSetupLogging;

  Pointer<Void>? _handle;
  bool _isLibraryLoaded = false;
  String? _lastError;
  String? _lastLoadedModelPath;

  FfiBridge() {
    // Load the library
    try {
      if (Platform.isWindows) {
        // Find the absolute path to the native build folder
        // Note: Directory.current can vary in isolates, so we might need a more stable way later
        // but for now we ensure we have a valid base path.
        // final executableDir = File(Platform.resolvedExecutable).parent.path;
        
        // During development, the DLLs are in the native build folder
        final projectRoot = Directory.current.path;
        final nativeBuildDir = p.join(projectRoot, 'native', 'ai_core', 'build_final_release', 'Release');
        
        try {
          // New llama.cpp multi-DLL structure
          // Load all dependencies from the Release folder where they were co-located
          DynamicLibrary.open(p.join(nativeBuildDir, 'ggml-base.dll'));
          DynamicLibrary.open(p.join(nativeBuildDir, 'ggml-cpu.dll'));
          DynamicLibrary.open(p.join(nativeBuildDir, 'ggml.dll'));
          DynamicLibrary.open(p.join(nativeBuildDir, 'llama.dll'));
          
          final dllPath = p.join(nativeBuildDir, 'mindflow_ai.dll');
          _dylib = DynamicLibrary.open(dllPath);
          _isLibraryLoaded = true;
        } catch (e) {
          _setLastError('Failed to load Windows native dependencies: $e');
          debugPrint('Warning: Failed to load dependent DLLs from build folder: $e');
          // Fallback to simple load (in case they are in the runner folder)
          try {
            _dylib = DynamicLibrary.open('mindflow_ai.dll');
            _isLibraryLoaded = true;
          } catch (e2) {
            _setLastError('Failed to load Windows mindflow_ai.dll: $e2');
            debugPrint('Error: Failed to load ai_core.dll: $e2');
          }
        }
      } else if (Platform.isAndroid || Platform.isLinux) {
        _dylib = DynamicLibrary.open('libmindflow_ai.so');
        _isLibraryLoaded = true;
      } else if (Platform.isIOS || Platform.isMacOS) {
        _dylib = DynamicLibrary.process();
        _isLibraryLoaded = true;
      } else {
        throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
      }

      if (_isLibraryLoaded) {
        // Look up functions
        _aiInit = _dylib.lookup<NativeFunction<AiInitNative>>('ai_init').asFunction();
        _aiShutdown = _dylib.lookup<NativeFunction<AiShutdownNative>>('ai_shutdown').asFunction();
        _aiLoadModel = _dylib.lookup<NativeFunction<AiLoadModelNative>>('ai_load_model').asFunction();
        _aiProcessNote = _dylib.lookup<NativeFunction<AiProcessNoteNative>>('ai_process_note').asFunction();
        _aiProcessChat = _dylib.lookup<NativeFunction<AiProcessChatNative>>('ai_process_chat').asFunction();
        _aiLastError = _dylib.lookup<NativeFunction<AiLastErrorNative>>('ai_last_error').asFunction();
        _aiFreeString = _dylib.lookup<NativeFunction<AiFreeStringNative>>('ai_free_string').asFunction();
        _aiSetupLogging = _dylib.lookup<NativeFunction<AiSetupLoggingNative>>('ai_setup_logging').asFunction();
      }
    } catch (e) {
      _setLastError('Failed to setup FfiBridge: $e');
      debugPrint('Failed to setup FfiBridge: $e');
    }
  }

  bool get isLoaded => _isLibraryLoaded;
  bool get isInitialized => _handle != null;
  String? get lastError => _lastError;

  String _encodeFailure(String stage, String error) {
    return jsonEncode({
      'stage': stage,
      'error': error,
    });
  }

  void _setLastError(String error) {
    _lastError = error;
  }

  String? _resolveNativeError() {
    if (_handle == null || !_isLibraryLoaded) return _lastError;
    try {
      final ptr = _aiLastError(_handle!);
      if (ptr == nullptr) return _lastError;
      final nativeError = ptr.toDartString();
      if (nativeError.isEmpty) return _lastError;
      return nativeError;
    } catch (_) {
      return _lastError;
    }
  }

  bool init() {
    if (_handle != null) return true;
    if (!_isLibraryLoaded) {
      _setLastError(_lastError ?? 'Native library is not loaded.');
      return false;
    }

    final handlePtr = calloc<Pointer<Void>>();
    try {
      final res = _aiInit(handlePtr);
      if (res == 0) {
        _handle = handlePtr.value;
        _lastError = null;
        return true;
      }
      _setLastError('ai_init failed with code $res');
      return false;
    } finally {
      calloc.free(handlePtr);
    }
  }

  void setupLogging(String logFilePath) {
    if (!_isLibraryLoaded) return;
    final pathPtr = logFilePath.toNativeUtf8();
    try {
      _aiSetupLogging(pathPtr);
    } finally {
      calloc.free(pathPtr);
    }
  }

  bool loadModel(String modelPath) {
    if (_handle == null) {
      _setLastError('ai_load_model called before bridge initialization.');
      return false;
    }
    if (modelPath == _lastLoadedModelPath) return true;

    final pathPtr = modelPath.toNativeUtf8();
    try {
      final res = _aiLoadModel(_handle!, pathPtr);
      if (res == 0) {
        _lastLoadedModelPath = modelPath;
        _lastError = null;
        return true;
      }

      final nativeError = _resolveNativeError();
      _setLastError(nativeError ?? 'ai_load_model failed with code $res');
      return false;
    } finally {
      calloc.free(pathPtr);
    }
  }

  String processNote(String input) {
    return _processText(
      stage: 'process_note',
      input: input,
      processor: _aiProcessNote,
    );
  }

  String processChat(String prompt) {
    return _processText(
      stage: 'process_chat',
      input: prompt,
      processor: _aiProcessChat,
    );
  }

  String _processText({
    required String stage,
    required String input,
    required int Function(
      Pointer<Void> handle,
      Pointer<Utf8> inputText,
      Pointer<Pointer<Utf8>> outputText,
    )
        processor,
  }) {
    if (_handle == null) {
      final error = _lastError ?? 'Handle not initialized';
      return _encodeFailure('bridge_init', error);
    }
    
    final inputPtr = input.toNativeUtf8();
    final outputPtr = calloc<Pointer<Utf8>>();
    
    try {
      final res = processor(_handle!, inputPtr, outputPtr);
      if (res == 0 && outputPtr.value != nullptr) {
        _lastError = null;
        final result = outputPtr.value.toDartString();
        _aiFreeString(outputPtr.value);
        return result;
      }

      final nativeError = _resolveNativeError();
      _setLastError(nativeError ?? 'Inference failed with code $res');
      return _encodeFailure(stage, _lastError ?? 'Inference failed');
    } finally {
      calloc.free(inputPtr);
      calloc.free(outputPtr);
    }
  }

  void dispose() {
    if (_handle != null) {
      _aiShutdown(_handle!);
      _handle = null;
    }
    _lastLoadedModelPath = null;
  }
}
