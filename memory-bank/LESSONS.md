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
