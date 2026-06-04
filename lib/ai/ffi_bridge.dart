import 'dart:ffi';
import 'dart:convert';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:mind_flow/ai/domain/entities/ai_backend_type.dart';
import 'package:mind_flow/ai/domain/ai_multimodal_request.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';

// Native function signatures
typedef AiInitNative = Int32 Function(Pointer<Pointer<Void>> outHandle);
typedef AiInit = int Function(Pointer<Pointer<Void>> outHandle);

typedef AiShutdownNative = Int32 Function(Pointer<Void> handle);
typedef AiShutdown = int Function(Pointer<Void> handle);

typedef AiLoadModelNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
);
typedef AiLoadModel = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
);

typedef AiLoadModelWithBackendNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
);
typedef AiLoadModelWithBackend = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
);

typedef AiLoadModelWithBackendProfileNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
  Pointer<Utf8> runtimeProfile,
);
typedef AiLoadModelWithBackendProfile = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
  Pointer<Utf8> runtimeProfile,
);

typedef AiUnloadModelNative = Int32 Function(Pointer<Void> handle);
typedef AiUnloadModel = int Function(Pointer<Void> handle);

typedef AiSetRuntimeProfileNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> runtimeProfile,
);
typedef AiSetRuntimeProfile = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> runtimeProfile,
);

typedef AiProcessNoteNative = Int32 Function(Pointer<Void> handle,
    Pointer<Utf8> inputText, Pointer<Pointer<Utf8>> outputJson);
typedef AiProcessNote = int Function(Pointer<Void> handle,
    Pointer<Utf8> inputText, Pointer<Pointer<Utf8>> outputJson);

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

typedef AiStreamCallbackNative = Void Function(
  Pointer<Utf8> chunkText,
  Pointer<Void> userData,
);

final class AiImageInputNative extends Struct {
  external Pointer<Utf8> path;

  external Pointer<Uint8> bytes;

  @IntPtr()
  external int byteCount;
}

@immutable
class NativeImagePayloadSnapshot {
  const NativeImagePayloadSnapshot({
    required this.path,
    required this.byteCount,
  });

  final String path;
  final int byteCount;
}

@visibleForTesting
List<NativeImagePayloadSnapshot> buildNativeImagePayloadsForTesting(
  List<AiImageInput> images,
) {
  return images
      .map(
        (image) => NativeImagePayloadSnapshot(
          path: image.path,
          byteCount: image.bytes.length,
        ),
      )
      .toList(growable: false);
}

typedef AiProcessNoteWithImagesNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> inputText,
  Pointer<AiImageInputNative> images,
  IntPtr imageCount,
  Pointer<Pointer<Utf8>> outputJson,
);
typedef AiProcessNoteWithImages = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> inputText,
  Pointer<AiImageInputNative> images,
  int imageCount,
  Pointer<Pointer<Utf8>> outputJson,
);

typedef AiProcessChatStreamNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> promptText,
  Pointer<NativeFunction<AiStreamCallbackNative>> callback,
  Pointer<Void> userData,
  Pointer<Pointer<Utf8>> outputText,
);
typedef AiProcessChatStream = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> promptText,
  Pointer<NativeFunction<AiStreamCallbackNative>> callback,
  Pointer<Void> userData,
  Pointer<Pointer<Utf8>> outputText,
);

typedef AiProcessChatStreamWithImagesNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> promptText,
  Pointer<AiImageInputNative> images,
  IntPtr imageCount,
  Pointer<NativeFunction<AiStreamCallbackNative>> callback,
  Pointer<Void> userData,
  Pointer<Pointer<Utf8>> outputText,
);
typedef AiProcessChatStreamWithImages = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> promptText,
  Pointer<AiImageInputNative> images,
  int imageCount,
  Pointer<NativeFunction<AiStreamCallbackNative>> callback,
  Pointer<Void> userData,
  Pointer<Pointer<Utf8>> outputText,
);

typedef AiProbeBackendNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
  Pointer<Pointer<Utf8>> outputJson,
);
typedef AiProbeBackend = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
  Pointer<Pointer<Utf8>> outputJson,
);

typedef AiBenchmarkBackendNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
  Pointer<Utf8> runtimeProfile,
  Pointer<Utf8> promptText,
  Pointer<Utf8> operationMode,
  Int32 maxGenTokens,
  Pointer<Pointer<Utf8>> outputJson,
);
typedef AiBenchmarkBackend = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
  Pointer<Utf8> backendType,
  Pointer<Utf8> runtimeProfile,
  Pointer<Utf8> promptText,
  Pointer<Utf8> operationMode,
  int maxGenTokens,
  Pointer<Pointer<Utf8>> outputJson,
);

typedef AiLastErrorNative = Pointer<Utf8> Function(Pointer<Void> handle);
typedef AiLastError = Pointer<Utf8> Function(Pointer<Void> handle);

typedef AiFreeStringNative = Void Function(Pointer<Utf8> str);
typedef AiFreeString = void Function(Pointer<Utf8> str);

typedef AiSetupLoggingNative = Void Function(Pointer<Utf8> logFilePath);
typedef AiSetupLogging = void Function(Pointer<Utf8> logFilePath);

typedef AiCancelActiveInferenceNative = Int32 Function();
typedef AiCancelActiveInference = int Function();

typedef AiRuntimeInfoNative = Pointer<Utf8> Function();
typedef AiRuntimeInfo = Pointer<Utf8> Function();

String? _runtimeProfileValue(String runtimeProfile, String key) {
  final marker = '$key=';
  final start = runtimeProfile.indexOf(marker);
  if (start == -1) {
    return null;
  }

  final valueStart = start + marker.length;
  final valueEnd = runtimeProfile.indexOf(';', valueStart);
  final rawValue = valueEnd == -1
      ? runtimeProfile.substring(valueStart)
      : runtimeProfile.substring(valueStart, valueEnd);
  final normalized = rawValue.trim().toLowerCase();
  return normalized.isEmpty ? null : normalized;
}

String _canonicalLiteRtExecutor(String runtimeProfile) {
  final explicit = _runtimeProfileValue(runtimeProfile, 'litert_executor');
  if (explicit == 'cpu' || explicit == 'gpu' || explicit == 'auto') {
    return explicit!;
  }
  if (runtimeProfile.contains('background_low_impact')) {
    return 'cpu';
  }
  return 'auto';
}

String _canonicalLiteRtVisionExecutor(String runtimeProfile) {
  final explicit = _runtimeProfileValue(
    runtimeProfile,
    'litert_vision_executor',
  );
  if (explicit == 'cpu' || explicit == 'gpu' || explicit == 'auto') {
    return explicit!;
  }
  if (runtimeProfile.contains('background_low_impact')) {
    return 'cpu';
  }
  return 'gpu';
}

String _canonicalLiteRtEngineProfile(String runtimeProfile) {
  final context = _runtimeProfileValue(runtimeProfile, 'litert_context');
  if (context == null) {
    return '';
  }
  return 'litert_context=$context';
}

String _modelResidencyKey({
  required String modelPath,
  required AiBackendType backendType,
  required String runtimeProfile,
}) {
  if (backendType != AiBackendType.androidLiteRtLm) {
    return '$modelPath|${backendType.value}';
  }

  final executor = _canonicalLiteRtExecutor(runtimeProfile);
  final visionExecutor = _canonicalLiteRtVisionExecutor(runtimeProfile);
  final engineProfile = _canonicalLiteRtEngineProfile(runtimeProfile);
  return '$modelPath|${backendType.value}|executor=$executor|vision=$visionExecutor|engine=$engineProfile';
}

@visibleForTesting
String? runtimeProfileValueForTesting(String runtimeProfile, String key) =>
    _runtimeProfileValue(runtimeProfile, key);

@visibleForTesting
String canonicalLiteRtExecutorForTesting(String runtimeProfile) =>
    _canonicalLiteRtExecutor(runtimeProfile);

@visibleForTesting
String canonicalLiteRtVisionExecutorForTesting(String runtimeProfile) =>
    _canonicalLiteRtVisionExecutor(runtimeProfile);

@visibleForTesting
String canonicalLiteRtEngineProfileForTesting(String runtimeProfile) =>
    _canonicalLiteRtEngineProfile(runtimeProfile);

@visibleForTesting
String modelResidencyKeyForTesting({
  required String modelPath,
  required AiBackendType backendType,
  required String runtimeProfile,
}) => _modelResidencyKey(
  modelPath: modelPath,
  backendType: backendType,
  runtimeProfile: runtimeProfile,
);

class FfiBridge {
  late DynamicLibrary _dylib;

  late AiInit _aiInit;
  late AiShutdown _aiShutdown;
  AiLoadModel? _aiLoadModel;
  AiLoadModelWithBackend? _aiLoadModelWithBackend;
  AiLoadModelWithBackendProfile? _aiLoadModelWithBackendProfile;
  AiUnloadModel? _aiUnloadModel;
  AiSetRuntimeProfile? _aiSetRuntimeProfile;
  late AiProcessNote _aiProcessNote;
  AiProcessNoteWithImages? _aiProcessNoteWithImages;
  late AiProcessChat _aiProcessChat;
  AiProcessChatStream? _aiProcessChatStream;
  AiProcessChatStreamWithImages? _aiProcessChatStreamWithImages;
  AiProbeBackend? _aiProbeBackend;
  AiBenchmarkBackend? _aiBenchmarkBackend;
  late AiLastError _aiLastError;
  late AiFreeString _aiFreeString;
  AiSetupLogging? _aiSetupLogging;
  AiCancelActiveInference? _aiCancelActiveInference;
  AiRuntimeInfo? _aiRuntimeInfo;

  Pointer<Void>? _handle;
  bool _isLibraryLoaded = false;
  String? _lastError;
  String? _lastLoadedModelPath;
  String? _lastLoadedResidencyKey;
  String? _lastAppliedRuntimeProfile;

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
        final nativeBuildDir = p.join(
            projectRoot, 'native', 'ai_core', 'build_final_release', 'Release');
        final nativeBuildDirectoryExists = Directory(nativeBuildDir).existsSync();
        final localDllPath = p.join(projectRoot, 'mindflow_ai.dll');
        final executableDllPath = p.join(
          File(Platform.resolvedExecutable).parent.path,
          'mindflow_ai.dll',
        );
        final localDllLikelyPresent =
            File(localDllPath).existsSync() || File(executableDllPath).existsSync();

        if (nativeBuildDirectoryExists) {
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
            debugPrint(
              'Warning: Failed to load dependent DLLs from build folder: $e',
            );
          }
        }
        if (!_isLibraryLoaded) {
          try {
            _dylib = DynamicLibrary.open('mindflow_ai.dll');
            _isLibraryLoaded = true;
          } catch (e) {
            _setLastError('Failed to load Windows mindflow_ai.dll: $e');
            if (nativeBuildDirectoryExists || localDllLikelyPresent) {
              debugPrint('Error: Failed to load ai_core.dll: $e');
            }
          }
        }
      } else if (Platform.isAndroid || Platform.isLinux) {
        _dylib = DynamicLibrary.open('libmindflow_ai.so');
        _isLibraryLoaded = true;
      } else if (Platform.isIOS || Platform.isMacOS) {
        _dylib = DynamicLibrary.process();
        _isLibraryLoaded = true;
      } else {
        throw UnsupportedError(
            'Unsupported platform: ${Platform.operatingSystem}');
      }

      if (_isLibraryLoaded) {
        try {
          _aiInit = _dylib
              .lookup<NativeFunction<AiInitNative>>('ai_init')
              .asFunction();
          _aiShutdown = _dylib
              .lookup<NativeFunction<AiShutdownNative>>('ai_shutdown')
              .asFunction();
          try {
            _aiLoadModelWithBackendProfile = _dylib
                .lookup<NativeFunction<AiLoadModelWithBackendProfileNative>>(
                  'ai_load_model_with_backend_profile',
                )
                .asFunction();
          } catch (_) {
            _aiLoadModelWithBackendProfile = null;
          }
          try {
            _aiLoadModelWithBackend = _dylib
                .lookup<NativeFunction<AiLoadModelWithBackendNative>>(
                  'ai_load_model_with_backend',
                )
                .asFunction();
          } catch (_) {
            _aiLoadModelWithBackend = null;
          }
          try {
            _aiLoadModel = _dylib
                .lookup<NativeFunction<AiLoadModelNative>>('ai_load_model')
                .asFunction();
          } catch (_) {
            _aiLoadModel = null;
          }
          if (_aiLoadModelWithBackend == null && _aiLoadModel == null) {
            throw ArgumentError(
              'Failed to lookup both ai_load_model_with_backend and ai_load_model.',
            );
          }
          try {
            _aiUnloadModel = _dylib
                .lookup<NativeFunction<AiUnloadModelNative>>('ai_unload_model')
                .asFunction();
          } catch (_) {
            _aiUnloadModel = null;
          }
          try {
            _aiSetRuntimeProfile = _dylib
                .lookup<NativeFunction<AiSetRuntimeProfileNative>>(
                  'ai_set_runtime_profile',
                )
                .asFunction();
          } catch (_) {
            _aiSetRuntimeProfile = null;
          }
          _aiProcessNote = _dylib
              .lookup<NativeFunction<AiProcessNoteNative>>('ai_process_note')
              .asFunction();
          try {
            _aiProcessNoteWithImages = _dylib
                .lookup<NativeFunction<AiProcessNoteWithImagesNative>>(
                  'ai_process_note_with_images',
                )
                .asFunction();
          } catch (_) {
            _aiProcessNoteWithImages = null;
          }
          _aiProcessChat = _dylib
              .lookup<NativeFunction<AiProcessChatNative>>('ai_process_chat')
              .asFunction();
          try {
            _aiProcessChatStream = _dylib
                .lookup<NativeFunction<AiProcessChatStreamNative>>(
                  'ai_process_chat_stream',
                )
                .asFunction();
          } catch (_) {
            _aiProcessChatStream = null;
          }
          try {
            _aiProcessChatStreamWithImages = _dylib
                .lookup<NativeFunction<AiProcessChatStreamWithImagesNative>>(
                  'ai_process_chat_stream_with_images',
                )
                .asFunction();
          } catch (_) {
            _aiProcessChatStreamWithImages = null;
          }
          _aiLastError = _dylib
              .lookup<NativeFunction<AiLastErrorNative>>('ai_last_error')
              .asFunction();
          _aiFreeString = _dylib
              .lookup<NativeFunction<AiFreeStringNative>>('ai_free_string')
              .asFunction();
        } catch (e) {
          _isLibraryLoaded = false;
          _setLastError('Failed to bind required native AI symbols: $e');
          debugPrint('Failed to bind required native AI symbols: $e');
          return;
        }

        try {
          _aiProbeBackend = _dylib
              .lookup<NativeFunction<AiProbeBackendNative>>('ai_probe_backend')
              .asFunction();
        } catch (_) {
          _aiProbeBackend = null;
        }

        try {
          _aiBenchmarkBackend = _dylib
              .lookup<NativeFunction<AiBenchmarkBackendNative>>(
                'ai_benchmark_backend',
              )
              .asFunction();
        } catch (_) {
          _aiBenchmarkBackend = null;
        }

        try {
          _aiSetupLogging = _dylib
              .lookup<NativeFunction<AiSetupLoggingNative>>('ai_setup_logging')
              .asFunction();
        } catch (_) {
          _aiSetupLogging = null;
        }
        try {
          _aiCancelActiveInference = _dylib
              .lookup<NativeFunction<AiCancelActiveInferenceNative>>(
                'ai_cancel_active_inference',
              )
              .asFunction();
        } catch (_) {
          _aiCancelActiveInference = null;
        }
        try {
          _aiRuntimeInfo = _dylib
              .lookup<NativeFunction<AiRuntimeInfoNative>>('ai_runtime_info')
              .asFunction();
        } catch (_) {
          _aiRuntimeInfo = null;
        }
      }
    } catch (e) {
      _setLastError('Failed to setup FfiBridge: $e');
      debugPrint('Failed to setup FfiBridge: $e');
    }
  }

  @visibleForTesting
  FfiBridge.test({
    AiLoadModel? loadModel,
    AiLoadModelWithBackend? loadModelWithBackend,
    AiLoadModelWithBackendProfile? loadModelWithBackendProfile,
    AiUnloadModel? unloadModel,
    AiSetRuntimeProfile? setRuntimeProfile,
  }) {
    _isLibraryLoaded = true;
    _handle = Pointer<Void>.fromAddress(1);
    _aiLoadModel = loadModel;
    _aiLoadModelWithBackend = loadModelWithBackend;
    _aiLoadModelWithBackendProfile = loadModelWithBackendProfile;
    _aiUnloadModel = unloadModel;
    _aiSetRuntimeProfile = setRuntimeProfile;
  }

  bool get isLoaded => _isLibraryLoaded;
  bool get isInitialized => _handle != null;
  String? get lastError => _lastError;

  Map<String, Object?> nativeRuntimeInfo() {
    final base = <String, Object?>{
      'libraryLoaded': _isLibraryLoaded,
      'runtimeInfoSymbol': _aiRuntimeInfo != null,
      'loadModelWithBackendProfileSymbol':
          _aiLoadModelWithBackendProfile != null,
      'noteWithImagesSymbol': _aiProcessNoteWithImages != null,
      'chatStreamSymbol': _aiProcessChatStream != null,
      'chatStreamWithImagesSymbol': _aiProcessChatStreamWithImages != null,
      'probeBackendSymbol': _aiProbeBackend != null,
      'benchmarkBackendSymbol': _aiBenchmarkBackend != null,
      'cancelActiveInferenceSymbol': _aiCancelActiveInference != null,
    };
    if (!_isLibraryLoaded) {
      return <String, Object?>{
        ...base,
        'available': false,
        'error': _lastError ?? 'Native library is not loaded.',
      };
    }
    if (_aiRuntimeInfo == null) {
      return <String, Object?>{
        ...base,
        'available': false,
        'error': 'Installed native AI library does not expose ai_runtime_info.',
      };
    }
    try {
      final infoPtr = _aiRuntimeInfo!();
      if (infoPtr == nullptr) {
        return <String, Object?>{
          ...base,
          'available': false,
          'error': 'ai_runtime_info returned null.',
        };
      }
      final decoded = jsonDecode(infoPtr.toDartString());
      if (decoded is Map<String, dynamic>) {
        return <String, Object?>{
          ...base,
          'available': true,
          ...decoded,
        };
      }
      return <String, Object?>{
        ...base,
        'available': false,
        'error': 'ai_runtime_info returned a non-object payload.',
      };
    } catch (error) {
      return <String, Object?>{
        ...base,
        'available': false,
        'error': 'Failed to read ai_runtime_info: $error',
      };
    }
  }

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
    if (!_isLibraryLoaded || _aiSetupLogging == null) return;
    final pathPtr = logFilePath.toNativeUtf8();
    try {
      _aiSetupLogging!(pathPtr);
    } finally {
      calloc.free(pathPtr);
    }
  }

  bool cancelActiveInference() {
    if (!_isLibraryLoaded || _aiCancelActiveInference == null) {
      return false;
    }
    try {
      return _aiCancelActiveInference!() == 0;
    } catch (error) {
      _setLastError('Failed to cancel active inference: $error');
      return false;
    }
  }

  static bool requestActiveInferenceCancel() {
    final bridge = FfiBridge();
    return bridge.cancelActiveInference();
  }

  bool loadModel(String modelPath) {
    if (_handle == null) {
      _setLastError('ai_load_model called before bridge initialization.');
      return false;
    }
    final residencyKey = _modelResidencyKey(
      modelPath: modelPath,
      backendType: AiBackendType.llamaCpu,
      runtimeProfile: 'standard',
    );
    if (modelPath == _lastLoadedModelPath &&
        residencyKey == _lastLoadedResidencyKey) {
      return true;
    }

    if (_aiLoadModel != null) {
      final pathPtr = modelPath.toNativeUtf8();
      try {
        final res = _aiLoadModel!(_handle!, pathPtr);
        if (res == 0) {
          _lastLoadedModelPath = modelPath;
          _lastLoadedResidencyKey = residencyKey;
          _lastAppliedRuntimeProfile = 'standard';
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

    return loadModelWithBackend(modelPath, AiBackendType.llamaCpu);
  }

  bool loadModelWithBackend(
    String modelPath,
    AiBackendType backendType, {
    String runtimeProfile = 'standard',
  }) {
    if (_handle == null) {
      _setLastError('ai_load_model called before bridge initialization.');
      return false;
    }
    final residencyKey = _modelResidencyKey(
      modelPath: modelPath,
      backendType: backendType,
      runtimeProfile: runtimeProfile,
    );
    final cacheHit = modelPath == _lastLoadedModelPath &&
        residencyKey == _lastLoadedResidencyKey;
    debugPrint(
      '[FfiBridge] load identity: backend=${backendType.value}, '
      'profile=$runtimeProfile, residencyKey=$residencyKey, '
      'last=$_lastLoadedResidencyKey, cacheHit=$cacheHit',
    );
    if (cacheHit) {
      if (backendType != AiBackendType.androidLiteRtLm ||
          runtimeProfile == _lastAppliedRuntimeProfile) {
        return true;
      }

      final applied = _aiSetRuntimeProfile != null &&
          setRuntimeProfile(runtimeProfile);
      if (applied) {
        _lastAppliedRuntimeProfile = runtimeProfile;
        debugPrint(
          '[FfiBridge] Reused LiteRT residency and applied request profile '
          'without reload: $runtimeProfile',
        );
        return true;
      }
      debugPrint(
        '[FfiBridge] LiteRT residency matched but runtime-profile update '
        'failed; falling back to reload for $runtimeProfile',
      );
    }

    if (_aiLoadModelWithBackendProfile == null &&
        _aiLoadModelWithBackend == null) {
      if (!backendType.isCpuFallback) {
        _setLastError(
          'The installed native AI library only supports CPU loading.',
        );
        return false;
      }
      return loadModel(modelPath);
    }

    final pathPtr = modelPath.toNativeUtf8();
    final backendPtr = backendType.value.toNativeUtf8();
    final profilePtr = runtimeProfile.toNativeUtf8();
    try {
      final res = _aiLoadModelWithBackendProfile != null
          ? _aiLoadModelWithBackendProfile!(
              _handle!,
              pathPtr,
              backendPtr,
              profilePtr,
            )
          : _aiLoadModelWithBackend!(_handle!, pathPtr, backendPtr);
      if (res == 0) {
        _lastLoadedModelPath = modelPath;
        _lastLoadedResidencyKey = residencyKey;
        _lastAppliedRuntimeProfile = runtimeProfile;
        if (_aiLoadModelWithBackendProfile == null &&
            backendType == AiBackendType.androidLiteRtLm &&
            _aiSetRuntimeProfile != null) {
          final applied = setRuntimeProfile(runtimeProfile);
          if (applied) {
            _lastAppliedRuntimeProfile = runtimeProfile;
          }
        }
        _lastError = null;
        return true;
      }

      final nativeError = _resolveNativeError();
      _setLastError(nativeError ?? 'ai_load_model failed with code $res');
      return false;
    } finally {
      calloc.free(pathPtr);
      calloc.free(backendPtr);
      calloc.free(profilePtr);
    }
  }

  bool unloadModel() {
    if (_handle == null) {
      return true;
    }
    _lastLoadedModelPath = null;
    _lastLoadedResidencyKey = null;
    _lastAppliedRuntimeProfile = null;
    if (_aiUnloadModel == null) {
      final previousHandle = _handle!;
      _handle = null;
      final shutdownResult = _aiShutdown(previousHandle);
      if (shutdownResult != 0) {
        _setLastError('ai_shutdown failed with code $shutdownResult');
        return false;
      }
      final reinitialized = init();
      if (reinitialized) {
        _lastError = null;
      }
      return reinitialized;
    }

    final res = _aiUnloadModel!(_handle!);
    if (res == 0) {
      _lastError = null;
      return true;
    }
    final nativeError = _resolveNativeError();
    _setLastError(nativeError ?? 'ai_unload_model failed with code $res');
    return false;
  }

  bool setRuntimeProfile(String runtimeProfile) {
    if (_handle == null) {
      _setLastError(
          'ai_set_runtime_profile called before bridge initialization.');
      return false;
    }
    if (_aiSetRuntimeProfile == null) {
      return false;
    }

    final profilePtr = runtimeProfile.toNativeUtf8();
    try {
      final res = _aiSetRuntimeProfile!(_handle!, profilePtr);
      if (res == 0) {
        _lastError = null;
        return true;
      }
      final nativeError = _resolveNativeError();
      _setLastError(
        nativeError ?? 'ai_set_runtime_profile failed with code $res',
      );
      return false;
    } finally {
      calloc.free(profilePtr);
    }
  }

  Map<String, dynamic> probeBackend(
    String modelPath,
    AiBackendType backendType,
  ) {
    if (_aiProbeBackend == null) {
      if (!backendType.isCpuFallback) {
        return <String, dynamic>{
          'success': false,
          'available': false,
          'compatible': false,
          'reason': backendType == AiBackendType.llamaVulkan
              ? 'The installed native AI library does not expose Vulkan backend probing.'
              : backendType == AiBackendType.androidQnnNpu
                  ? 'The installed native AI library does not expose Android NPU backend probing.'
                  : 'This backend is not available in the current app build.',
          'memoryMb': 0,
        };
      }
      final modelFile = File(modelPath);
      if (!modelFile.existsSync()) {
        return <String, dynamic>{
          'success': false,
          'available': false,
          'compatible': false,
          'reason': 'model_not_found',
          'memoryMb': 0,
        };
      }
      final memoryMb = modelFile.lengthSync() / (1024 * 1024);
      final loaded = loadModel(modelPath);
      return <String, dynamic>{
        'success': loaded,
        'available': loaded,
        'compatible': loaded,
        'reason': loaded
            ? 'cpu_backend_available_legacy'
            : (_lastError ?? 'legacy_cpu_probe_failed'),
        'memoryMb': memoryMb,
      };
    }
    if (_handle == null) {
      return <String, dynamic>{
        'success': false,
        'available': false,
        'compatible': false,
        'reason': _lastError ?? 'Handle not initialized.',
      };
    }
    final response = _callStringFunction(
      stage: 'probe_backend',
      action: (outputPtr) {
        final pathPtr = modelPath.toNativeUtf8();
        final backendPtr = backendType.value.toNativeUtf8();
        try {
          return _aiProbeBackend!(_handle!, pathPtr, backendPtr, outputPtr);
        } finally {
          calloc.free(pathPtr);
          calloc.free(backendPtr);
        }
      },
    );
    return _decodeJsonMap(response);
  }

  Map<String, dynamic> benchmarkBackend({
    required String modelPath,
    required AiBackendType backendType,
    required String prompt,
    String operationMode = 'chat',
    required int maxGenTokens,
    String runtimeProfile = 'standard',
  }) {
    if (_aiBenchmarkBackend == null) {
      if (!backendType.isCpuFallback) {
        return <String, dynamic>{
          'success': false,
          'error': backendType == AiBackendType.llamaVulkan
              ? 'The installed native AI library does not expose Vulkan benchmarking.'
              : backendType == AiBackendType.androidQnnNpu
                  ? 'The installed native AI library does not expose Android NPU benchmarking.'
                  : 'This backend benchmark is unavailable in the current app build.',
        };
      }
      return _legacyCpuBenchmark(
        modelPath: modelPath,
        prompt: prompt,
      );
    }
    if (_handle == null) {
      return <String, dynamic>{
        'success': false,
        'error': _lastError ?? 'Handle not initialized.',
      };
    }
    final response = _callStringFunction(
      stage: 'benchmark_backend',
      action: (outputPtr) {
        final pathPtr = modelPath.toNativeUtf8();
        final backendPtr = backendType.value.toNativeUtf8();
        final runtimeProfilePtr = runtimeProfile.toNativeUtf8();
        final promptPtr = prompt.toNativeUtf8();
        final operationModePtr = operationMode.toNativeUtf8();
        try {
          return _aiBenchmarkBackend!(
            _handle!,
            pathPtr,
            backendPtr,
            runtimeProfilePtr,
            promptPtr,
            operationModePtr,
            maxGenTokens,
            outputPtr,
          );
        } finally {
          calloc.free(pathPtr);
          calloc.free(backendPtr);
          calloc.free(runtimeProfilePtr);
          calloc.free(promptPtr);
          calloc.free(operationModePtr);
        }
      },
    );
    return _decodeJsonMap(response);
  }

  Map<String, dynamic> _legacyCpuBenchmark({
    required String modelPath,
    required String prompt,
  }) {
    final modelFile = File(modelPath);
    final memoryMb =
        modelFile.existsSync() ? modelFile.lengthSync() / (1024 * 1024) : 0.0;
    if (!loadModel(modelPath)) {
      return <String, dynamic>{
        'success': false,
        'error': _lastError ?? 'Failed to load the CPU model.',
        'memoryMb': memoryMb,
      };
    }

    final watch = Stopwatch()..start();
    final response = processChat(prompt);
    watch.stop();
    final failurePayload = _decodeFailurePayload(response);
    if (failurePayload != null) {
      return <String, dynamic>{
        'success': false,
        'error': failurePayload['error']?.toString() ?? 'Benchmark failed.',
        'memoryMb': memoryMb,
      };
    }

    final trimmedResponse = response.trim();
    final emptyButTimedBenchmark = trimmedResponse.isEmpty;
    final generatedTokens = _estimateGeneratedTokens(trimmedResponse);
    final totalMs = watch.elapsedMilliseconds;
    final estimatedFirstTokenMs =
        generatedTokens <= 0 ? totalMs : (totalMs / generatedTokens).round();
    final firstTokenMs = generatedTokens <= 0
        ? totalMs
        : estimatedFirstTokenMs <= 0
            ? 1
            : estimatedFirstTokenMs > totalMs && totalMs > 0
                ? totalMs
                : estimatedFirstTokenMs;
    final decodeMsPerToken =
        generatedTokens <= 0 ? totalMs.toDouble() : totalMs / generatedTokens;

    return <String, dynamic>{
      'success': trimmedResponse.isNotEmpty || emptyButTimedBenchmark,
      'promptMs': totalMs,
      'firstTokenMs': firstTokenMs,
      'decodeMsPerToken': decodeMsPerToken,
      'generatedTokens': generatedTokens,
      'totalMs': totalMs,
      'memoryMb': memoryMb,
      if (trimmedResponse.isEmpty && !emptyButTimedBenchmark)
        'error': 'Benchmark returned an empty reply.',
    };
  }

  Map<String, dynamic>? _decodeFailurePayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> &&
          decoded['error'] is String &&
          (decoded.containsKey('stage') ||
              decoded['success'] == false ||
              decoded.length == 1)) {
        return decoded;
      }
    } catch (_) {
      // Plain-text chat responses are expected here.
    }
    return null;
  }

  int _estimateGeneratedTokens(String response) {
    if (response.isEmpty) {
      return 0;
    }
    return response
        .split(RegExp(r'\s+'))
        .where((item) => item.trim().isNotEmpty)
        .length;
  }

  T _withNativeImageInputs<T>(
    List<AiImageInput> images,
    T Function(Pointer<AiImageInputNative> imagePtr, int imageCount) run,
  ) {
    if (images.isEmpty) {
      return run(nullptr.cast<AiImageInputNative>(), 0);
    }

    final nativeImages = calloc<AiImageInputNative>(images.length);
    final allocatedPaths = <Pointer<Utf8>>[];
    final allocatedBytes = <Pointer<Uint8>>[];
    try {
      for (var index = 0; index < images.length; index++) {
        final image = images[index];
        final pathPtr = image.path.toNativeUtf8();
        allocatedPaths.add(pathPtr);
        final bytesPtr = calloc<Uint8>(image.bytes.length);
        allocatedBytes.add(bytesPtr);
        bytesPtr.asTypedList(image.bytes.length).setAll(0, image.bytes);
        nativeImages[index].path = pathPtr;
        nativeImages[index].bytes = bytesPtr;
        nativeImages[index].byteCount = image.bytes.length;
      }
      return run(nativeImages, images.length);
    } finally {
      for (final pathPtr in allocatedPaths) {
        calloc.free(pathPtr);
      }
      for (final bytesPtr in allocatedBytes) {
        calloc.free(bytesPtr);
      }
      calloc.free(nativeImages);
    }
  }

  String processNote(String input) {
    return _processText(
      stage: 'process_note',
      input: input,
      processor: _aiProcessNote,
    );
  }

  String processMultimodalNote(
    String input,
    List<AiImageInput> images,
  ) {
    if (_aiProcessNoteWithImages == null || images.isEmpty) {
      return processNote(input);
    }
    if (_handle == null) {
      final error = _lastError ?? 'Handle not initialized';
      return _encodeFailure('bridge_init', error);
    }

    final inputPtr = input.toNativeUtf8();
    final outputPtr = calloc<Pointer<Utf8>>();
    try {
      return _withNativeImageInputs(images, (nativeImages, imageCount) {
        final res = _aiProcessNoteWithImages!(
          _handle!,
          inputPtr,
          nativeImages,
          imageCount,
          outputPtr,
        );
        if (res == 0 && outputPtr.value != nullptr) {
          _lastError = null;
          final result = outputPtr.value.toDartString();
          _aiFreeString(outputPtr.value);
          return result;
        }

        final nativeError = _resolveNativeError();
        _setLastError(nativeError ?? 'Inference failed with code $res');
        return _encodeFailure(
          'process_note_multimodal',
          _lastError ?? 'Inference failed',
        );
      });
    } finally {
      calloc.free(inputPtr);
      calloc.free(outputPtr);
    }
  }

  String processChat(String prompt) {
    return _processText(
      stage: 'process_chat',
      input: prompt,
      processor: _aiProcessChat,
    );
  }

  String processChatStream(
    String prompt, {
    required void Function(String chunk) onChunk,
  }) {
    if (_aiProcessChatStream == null) {
      final response = processChat(prompt);
      final failurePayload = _decodeFailurePayload(response);
      if (failurePayload == null && response.isNotEmpty) {
        onChunk(response);
      }
      return response;
    }

    if (_handle == null) {
      final error = _lastError ?? 'Handle not initialized';
      return _encodeFailure('bridge_init', error);
    }

    final promptPtr = prompt.toNativeUtf8();
    final outputPtr = calloc<Pointer<Utf8>>();
    final callback = NativeCallable<AiStreamCallbackNative>.isolateLocal(
      (Pointer<Utf8> chunkPtr, Pointer<Void> _) {
        if (chunkPtr == nullptr) {
          return;
        }
        final chunk = chunkPtr.toDartString();
        if (chunk.isEmpty) {
          return;
        }
        onChunk(chunk);
      },
    );

    try {
      final res = _aiProcessChatStream!(
        _handle!,
        promptPtr,
        callback.nativeFunction,
        nullptr,
        outputPtr,
      );
      if (res == 0 && outputPtr.value != nullptr) {
        _lastError = null;
        final result = outputPtr.value.toDartString();
        _aiFreeString(outputPtr.value);
        return result;
      }

      final nativeError = _resolveNativeError();
      _setLastError(nativeError ?? 'Inference failed with code $res');
      return _encodeFailure('process_chat', _lastError ?? 'Inference failed');
    } finally {
      callback.close();
      calloc.free(promptPtr);
      calloc.free(outputPtr);
    }
  }

  String processMultimodalChatStream(
    String prompt,
    List<AiImageInput> images, {
    required void Function(String chunk) onChunk,
  }) {
    if (_aiProcessChatStreamWithImages == null || images.isEmpty) {
      return processChatStream(prompt, onChunk: onChunk);
    }
    if (_handle == null) {
      final error = _lastError ?? 'Handle not initialized';
      return _encodeFailure('bridge_init', error);
    }

    final promptPtr = prompt.toNativeUtf8();
    final outputPtr = calloc<Pointer<Utf8>>();
    final callback = NativeCallable<AiStreamCallbackNative>.isolateLocal(
      (Pointer<Utf8> chunkPtr, Pointer<Void> _) {
        if (chunkPtr == nullptr) {
          return;
        }
        final chunk = chunkPtr.toDartString();
        if (chunk.isEmpty) {
          return;
        }
        onChunk(chunk);
      },
    );

    try {
      return _withNativeImageInputs(images, (nativeImages, imageCount) {
        final res = _aiProcessChatStreamWithImages!(
          _handle!,
          promptPtr,
          nativeImages,
          imageCount,
          callback.nativeFunction,
          nullptr,
          outputPtr,
        );
        if (res == 0 && outputPtr.value != nullptr) {
          _lastError = null;
          final result = outputPtr.value.toDartString();
          _aiFreeString(outputPtr.value);
          return result;
        }

        final nativeError = _resolveNativeError();
        _setLastError(nativeError ?? 'Inference failed with code $res');
        return _encodeFailure(
          'process_chat_multimodal',
          _lastError ?? 'Inference failed',
        );
      });
    } finally {
      callback.close();
      calloc.free(promptPtr);
      calloc.free(outputPtr);
    }
  }

  String _processText({
    required String stage,
    required String input,
    required int Function(
      Pointer<Void> handle,
      Pointer<Utf8> inputText,
      Pointer<Pointer<Utf8>> outputText,
    ) processor,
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

  String _callStringFunction({
    required String stage,
    required int Function(Pointer<Pointer<Utf8>> outputText) action,
  }) {
    if (_handle == null) {
      final error = _lastError ?? 'Handle not initialized';
      return _encodeFailure('bridge_init', error);
    }

    final outputPtr = calloc<Pointer<Utf8>>();
    try {
      final res = action(outputPtr);
      if (res == 0 && outputPtr.value != nullptr) {
        _lastError = null;
        final result = outputPtr.value.toDartString();
        _aiFreeString(outputPtr.value);
        return result;
      }

      final nativeError = _resolveNativeError();
      _setLastError(nativeError ?? 'Native call failed with code $res');
      return _encodeFailure(stage, _lastError ?? 'Native call failed');
    } finally {
      calloc.free(outputPtr);
    }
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

  void dispose() {
    if (_handle != null) {
      _aiShutdown(_handle!);
      _handle = null;
    }
    _lastLoadedModelPath = null;
    _lastLoadedResidencyKey = null;
    _lastAppliedRuntimeProfile = null;
  }
}
