# Lessons Learned: Project Resolution & Windows Path Issues

## Gradle "Different Roots" Error
- **Problem**: In Gradle 8+, setting a custom `buildDir` for subprojects (plugins) that reside on a different drive (e.g., project on `D:`, Pub cache on `C:`) causes a "different roots" error during compilation.
- **Solution**: Avoid overriding `project.buildDir` globally in the root `build.gradle` for all subprojects. Let Flutter's default build logic handle plugin build directories.

## Flutter "Native Assets" and Path Spaces
- **Problem**: Certain modern Flutter packages (like `objective_c` version 9.3.0) have build hooks that fail on Windows if the project path contains a space (e.g., `D:\Note app`).
- **Symptom**: Errors like `'D:\Note' is not recognized as an internal or external command`.
- **Workaround**: Rename the project folder to remove the space (e.g., `NoteApp`) before running `build_runner` or building the app.

## MindFlow App Structure
- The main application class is `MindFlowApp`, not `MyApp`. Ensure tests are updated to match.
- The `tools/` directory includes a bundled SDK which should be excluded from the analyzer to prevent noise.

## Project Rename & SDK Detection
- **Problem**: Renaming the project folder (e.g., from `D:\Note app` to `D:\NoteAppProject`) breaks absolute paths in `android/local.properties` and VS Code SDK discovery.
- **Solution**: 
    1. Update `android/local.properties` with the new absolute paths for `sdk.dir` and `flutter.sdk`.
    2. Add `"dart.flutterSdkPath": "tools/flutter"` to `.vscode/settings.json` to help VS Code find the bundled SDK.
    3. Delete `pubspec.lock` and run `flutter pub get` to refresh generated files.

## Antigravity Skill Integration
- **Structure**: Individual skills should be placed in `.agents/skills/<skill-name>/SKILL.md`.
- **Naming**: Using a prefix like `agency-` for imported agents helps distinguish between built-in capabilities and specialized roles.
- **Activation**: Agents can be activated in chat by mentioning their name (e.g., "@agency-mobile-app-builder") or describing their role.

## AI State Sync & Race Conditions
- **Problem**: When a note is created, Riverpod's `AsyncValue` may not have updated the UI state by the time the AI refinement process starts. Using `ref.read(allNotesProvider).asData!.value.firstWhere(...)` causes a "Bad state: No element" crash if the list is empty or hasn't refreshed.
- **Solution**: Always fetch the record directly from the database by ID using `getSingleOrNull()` before applying updates. Never rely on UI state for database mutations in background workers.

## Local AI Prompt Engineering (Qwen 0.8B)
- **Problem**: Smaller models (like 0.8B) are sensitive to prompt structure and often produce prosy text instead of pure JSON.
- **Solution**: 
    1. Use **ChatML tags** (`<|im_start|>`, `<|im_end|>`) as the model was trained on them.
    2. Provide **few-shot examples** (Input/Output pairs) within the system prompt.
### Windows Build Environment: Drive-Crossing Errors
- **Android jlink failure**: Verified that even with drive-local JDKs, Gradle's transformation process often fails on Windows due to deep pathing or specific AGP 8.x bugs when projects are on secondary drives.
- **Recommended Migration Path**: Move project to **`C:\NoteAppProject`** (avoid spaces and long parent paths).

### AI JSON Parsing: Literal Newlines
- **Problem**: LLMs often output literal `\n` characters inside JSON values, which `jsonDecode` fails on.
- **Solution**: Sanitize the raw AI string by replacing `\n` with `\\n` before attempting to parse.

## Android Build Precompiled Architecture
- **Problem**: Mixing Flutter, Gradle, CMake, and a heavy C++ library like llama.cpp causes fragile builds, recurrent multi-ABI conflicts (e.g., trying to build rmeabi-v7a despite filters), and long compilation times. Flutter also can lose track of the APK when custom native build logic alters target directories.
- **Solution**: Decouple the native AI engine code entirely. Use a custom uild_native.ps1 script to manually invoke NDK/CMake to compile libmindflow_ai.so once. Copy this prebuilt library to ndroid/app/src/main/jniLibs/arm64-v8a/ and remove all externalNativeBuild blocks from uild.gradle. Update Dart FFI to load the precompiled library name. If Flutter says it failed to produce an APK, check ndroid/app/build/outputs/apk/release/ firstthe APK is often successfully generated there.
