import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

// Native function signatures
typedef ai_init_native = Int32 Function(Pointer<Pointer<Void>> out_handle);
typedef AiInit = int Function(Pointer<Pointer<Void>> out_handle);

typedef ai_shutdown_native = Int32 Function(Pointer<Void> handle);
typedef AiShutdown = int Function(Pointer<Void> handle);

typedef ai_load_model_native = Int32 Function(Pointer<Void> handle, Pointer<Utf8> model_path);
typedef AiLoadModel = int Function(Pointer<Void> handle, Pointer<Utf8> model_path);

typedef ai_process_note_native = Int32 Function(
  Pointer<Void> handle, 
  Pointer<Utf8> input_text, 
  Pointer<Pointer<Utf8>> output_json
);
typedef AiProcessNote = int Function(
  Pointer<Void> handle, 
  Pointer<Utf8> input_text, 
  Pointer<Pointer<Utf8>> output_json
);

typedef ai_free_string_native = Void Function(Pointer<Utf8> str);
typedef AiFreeString = void Function(Pointer<Utf8> str);

class FfiBridge {
  late DynamicLibrary _dylib;
  
  late AiInit _aiInit;
  late AiShutdown _aiShutdown;
  late AiLoadModel _aiLoadModel;
  late AiProcessNote _aiProcessNote;
  late AiFreeString _aiFreeString;

  Pointer<Void>? _handle;
  bool _isLibraryLoaded = false;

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
          print('Warning: Failed to load dependent DLLs from build folder: $e');
          // Fallback to simple load (in case they are in the runner folder)
          try {
            _dylib = DynamicLibrary.open('mindflow_ai.dll');
            _isLibraryLoaded = true;
          } catch (e2) {
            print('Error: Failed to load ai_core.dll: $e2');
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
        _aiInit = _dylib.lookup<NativeFunction<ai_init_native>>('ai_init').asFunction();
        _aiShutdown = _dylib.lookup<NativeFunction<ai_shutdown_native>>('ai_shutdown').asFunction();
        _aiLoadModel = _dylib.lookup<NativeFunction<ai_load_model_native>>('ai_load_model').asFunction();
        _aiProcessNote = _dylib.lookup<NativeFunction<ai_process_note_native>>('ai_process_note').asFunction();
        _aiFreeString = _dylib.lookup<NativeFunction<ai_free_string_native>>('ai_free_string').asFunction();
      }
    } catch (e) {
      print('Failed to setup FfiBridge: $e');
    }
  }

  bool get isLoaded => _isLibraryLoaded;

  bool init() {
    if (!_isLibraryLoaded) return false;
    final handlePtr = calloc<Pointer<Void>>();
    try {
      final res = _aiInit(handlePtr);
      if (res == 0) {
        _handle = handlePtr.value;
        return true;
      }
      return false;
    } finally {
      calloc.free(handlePtr);
    }
  }

  String? _lastModelPath;

  bool loadModel(String modelPath) {
    if (_handle == null) return false;
    if (modelPath == _lastModelPath) return true; // Already loaded

    _lastModelPath = modelPath;
    final pathPtr = modelPath.toNativeUtf8();
    try {
      final res = _aiLoadModel(_handle!, pathPtr);
      return res == 0;
    } finally {
      calloc.free(pathPtr);
    }
  }

  String processNote(String input) {
    if (_handle == null) return '{"error": "Handle not initialized"}';
    
    final inputPtr = input.toNativeUtf8();
    final outputPtr = calloc<Pointer<Utf8>>();
    
    try {
      final res = _aiProcessNote(_handle!, inputPtr, outputPtr);
      if (res == 0 && outputPtr.value != nullptr) {
        final result = outputPtr.value.toDartString();
        _aiFreeString(outputPtr.value);
        return result;
      }
      return '{"error": "Inference failed with code $res"}';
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
  }
}
