import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

// Native function signatures
typedef AiInitNative = Int32 Function(Pointer<Pointer<Void>> outHandle);
typedef AiInit = int Function(Pointer<Pointer<Void>> outHandle);

typedef AiLoadModelNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
);
typedef AiLoadModel = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> modelPath,
);

typedef AiProcessNoteNative = Int32 Function(
  Pointer<Void> handle,
  Pointer<Utf8> inputText,
  Pointer<Pointer<Utf8>> outputJson,
);
typedef AiProcessNote = int Function(
  Pointer<Void> handle,
  Pointer<Utf8> inputText,
  Pointer<Pointer<Utf8>> outputJson,
);

void main() async {
  stdout.writeln('Starting standalone AI test...');

  const projectDir = 'C:/NoteAppProject';
  const nativeBuildDir =
      '$projectDir/native/ai_core/build-android-x86_64'; // Updated to match actual build dir naming
  const dllPath =
      '$projectDir/native/ai_core/build_final_release/Release/ai_core.dll';

  stdout.writeln('Loading dependencies...');
  DynamicLibrary.open('$nativeBuildDir/ggml-base.dll');
  DynamicLibrary.open('$nativeBuildDir/ggml-cpu.dll');
  DynamicLibrary.open('$nativeBuildDir/ggml.dll');
  DynamicLibrary.open('$nativeBuildDir/llama.dll');

  stdout.writeln('Loading ai_core.dll from $dllPath');
  final dylib = DynamicLibrary.open(dllPath);

  final aiInit = dylib
      .lookup<NativeFunction<AiInitNative>>('ai_init')
      .asFunction<AiInit>();
  final aiLoadModel = dylib
      .lookup<NativeFunction<AiLoadModelNative>>('ai_load_model')
      .asFunction<AiLoadModel>();
  final aiProcessNote = dylib
      .lookup<NativeFunction<AiProcessNoteNative>>('ai_process_note')
      .asFunction<AiProcessNote>();

  stdout.writeln('Calling ai_init...');
  final handlePtr = calloc<Pointer<Void>>();
  final initRes = aiInit(handlePtr);
  stdout.writeln('ai_init returned: $initRes');

  if (initRes != 0) return;

  final handle = handlePtr.value;

  const modelPath = r'C:\NoteAppProject\assets\models\Qwen3.5-0.8B-Q4_K_M.gguf';
  stdout.writeln('Calling ai_load_model with path: $modelPath');

  // WARNING: This is likely where it crashes
  final pathPtr = modelPath.toNativeUtf8();

  try {
    final loadRes = aiLoadModel(handle, pathPtr);
    stdout.writeln('ai_load_model returned: $loadRes');

    if (loadRes == 0) {
      stdout.writeln('Calling processNote...');
      final inputPtr = 'Hello world'.toNativeUtf8();
      final outputPtr = calloc<Pointer<Utf8>>();

      final procRes = aiProcessNote(handle, inputPtr, outputPtr);
      stdout.writeln('ai_process_note returned: $procRes');

      if (procRes == 0 && outputPtr.value != nullptr) {
        stdout.writeln('Output: ${outputPtr.value.toDartString()}');
      }
    }
  } catch (e) {
    stdout.writeln('Caught exception: $e');
  }

  stdout.writeln('Standalone test complete.');
}
