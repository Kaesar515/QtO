import 'dart:ffi';
import 'package:ffi/ffi.dart';

// Native function signatures
typedef ai_init_native = Int32 Function(Pointer<Pointer<Void>> out_handle);
typedef AiInit = int Function(Pointer<Pointer<Void>> out_handle);

typedef ai_load_model_native = Int32 Function(
    Pointer<Void> handle, Pointer<Utf8> model_path);
typedef AiLoadModel = int Function(
    Pointer<Void> handle, Pointer<Utf8> model_path);

typedef ai_process_note_native = Int32 Function(Pointer<Void> handle,
    Pointer<Utf8> input_text, Pointer<Pointer<Utf8>> output_json);
typedef AiProcessNote = int Function(Pointer<Void> handle,
    Pointer<Utf8> input_text, Pointer<Pointer<Utf8>> output_json);

void main() async {
  print("Starting standalone AI test...");

  const projectDir = 'C:/NoteAppProject';
  const nativeBuildDir =
      '$projectDir/native/ai_core/build-android-x86_64'; // Updated to match actual build dir naming
  const dllPath =
      '$projectDir/native/ai_core/build_final_release/Release/ai_core.dll';

  print("Loading dependencies...");
  DynamicLibrary.open('$nativeBuildDir/ggml-base.dll');
  DynamicLibrary.open('$nativeBuildDir/ggml-cpu.dll');
  DynamicLibrary.open('$nativeBuildDir/ggml.dll');
  DynamicLibrary.open('$nativeBuildDir/llama.dll');

  print("Loading ai_core.dll from $dllPath");
  final dylib = DynamicLibrary.open(dllPath);

  final aiInit = dylib
      .lookup<NativeFunction<ai_init_native>>('ai_init')
      .asFunction<AiInit>();
  final aiLoadModel = dylib
      .lookup<NativeFunction<ai_load_model_native>>('ai_load_model')
      .asFunction<AiLoadModel>();
  final aiProcessNote = dylib
      .lookup<NativeFunction<ai_process_note_native>>('ai_process_note')
      .asFunction<AiProcessNote>();

  print("Calling ai_init...");
  final handlePtr = calloc<Pointer<Void>>();
  final initRes = aiInit(handlePtr);
  print("ai_init returned: $initRes");

  if (initRes != 0) return;

  final handle = handlePtr.value;

  const modelPath = r'C:\NoteAppProject\assets\models\Qwen3.5-0.8B-Q4_K_M.gguf';
  print("Calling ai_load_model with path: $modelPath");

  // WARNING: This is likely where it crashes
  final pathPtr = modelPath.toNativeUtf8();

  try {
    final loadRes = aiLoadModel(handle, pathPtr);
    print("ai_load_model returned: $loadRes");

    if (loadRes == 0) {
      print("Calling processNote...");
      final inputPtr = "Hello world".toNativeUtf8();
      final outputPtr = calloc<Pointer<Utf8>>();

      final procRes = aiProcessNote(handle, inputPtr, outputPtr);
      print("ai_process_note returned: $procRes");

      if (procRes == 0 && outputPtr.value != nullptr) {
        print("Output: ${outputPtr.value.toDartString()}");
      }
    }
  } catch (e) {
    print("Caught exception: $e");
  }

  print("Standalone test complete.");
}
