import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef AiInitNative = Int32 Function(Pointer<Pointer<Void>>);
typedef AiInitDart = int Function(Pointer<Pointer<Void>>);

typedef AiLoadModelNative = Int32 Function(Pointer<Void>, Pointer<Utf8>);
typedef AiLoadModelDart = int Function(Pointer<Void>, Pointer<Utf8>);

typedef AiSetupLoggingNative = Void Function(Pointer<Utf8>);
typedef AiSetupLoggingDart = void Function(Pointer<Utf8>);

void main() async {
  stdout.writeln('Loading libmindflow_ai.so...');

  // Try loading the pre-compiled version for Windows if available, or just mock it to test logic
  const dylibPath =
      r'C:\NoteAppProject\native\ai_core\build\libmindflow_ai.dll';

  if (!await File(dylibPath).exists()) {
    stdout.writeln('Error: DLL not found at $dylibPath');
    return;
  }

  final dylib = DynamicLibrary.open(dylibPath);
  stdout.writeln('Library loaded successfully.');

  final aiInit = dylib.lookupFunction<AiInitNative, AiInitDart>('ai_init');
  final aiLoadModel =
      dylib.lookupFunction<AiLoadModelNative, AiLoadModelDart>('ai_load_model');
  final aiSetupLogging =
      dylib.lookupFunction<AiSetupLoggingNative, AiSetupLoggingDart>(
          'ai_setup_logging');

  final logPathPtr = r'C:\NoteAppProject\native\test_log.txt'.toNativeUtf8();
  aiSetupLogging(logPathPtr);
  calloc.free(logPathPtr);

  final handlePtr = calloc<Pointer<Void>>();
  final initRes = aiInit(handlePtr);
  stdout.writeln('ai_init returned: $initRes');

  if (initRes == 0) {
    stdout.writeln('Testing model load...');
    const modelPath =
        r'C:\NoteAppProject\assets\models\Qwen3.5-0.8B-Q4_K_M.gguf';
    final pathPtr = modelPath.toNativeUtf8();
    final loadRes = aiLoadModel(handlePtr.value, pathPtr);
    stdout.writeln('ai_load_model returned: $loadRes');
    calloc.free(pathPtr);
  }

  calloc.free(handlePtr);
}
