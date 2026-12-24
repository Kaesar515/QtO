# Android Developer Build Guide

Scope: this repository only. The website project is managed independently. Commands below prepare a local development build; they do not authorize publishing source, changing Git history or uploading a Play release.

## Prerequisites

- Git and Git LFS. Repository access is required while the repository is private.
- Flutter 3.41.4 stable with Dart 3.11.1, the locally verified toolchain. Use the official Flutter SDK/archive; local SDK copies under `tools/` are ignored and are not repository source.
- Android Studio/Android SDK Platform 36, a compatible JDK (Java 17 language target; Android Studio's bundled JBR works in the maintainer environment), Android build tools and NDK 28.2.13676358.
- Gradle 8.13 is selected by `android/gradle/wrapper/gradle-wrapper.properties`. Let Flutter/Android tooling provision wrapper binaries; machine-local wrapper executables/JARs are ignored.
- An arm64 Android device for actual app/AI acceptance. x86_64 is an explicit development option, not an advertised store ABI. AI installation needs model-sized free storage plus room for verification/staging; successful download is not enough until verification/promotion completes.

Run `flutter --version` and `flutter doctor -v`. Resolve missing Android licenses/SDK/JDK components using the normal Android tooling before building. Do not upgrade dependencies simply to silence version-availability notices.

## Obtain the source and native files

These instructions target the Android release branch shown below.

```sh
git lfs install
git clone --branch release/android-v1 --recurse-submodules https://github.com/Kaesar515/QtO.git
cd QtO
git lfs pull
```

Git LFS downloads large native libraries. For source inspection only, set GIT_LFS_SKIP_SMUDGE=1 before cloning. Fetch the libraries before building. QtO downloads optional AI models separately.

Required native binaries live in `android/app/src/main/jniLibs/arm64-v8a`. Check their size/SHA against `native_runtime_manifest.json` and the runtime contract. Preserve the matching library set; mixing old/new provider libraries is unsupported. Existing native verification helpers live in `native/ai_core/` and currently include maintainer-machine path assumptions; see the limitations below before using them from another checkout.

For rebuilding native code, initialize the recorded llama.cpp submodule commit and review the archived compressed local patch with [the vendor patch guide](../../native/ai_core/patches/README.md). Check it against the chosen revision before applying it; an archived working-tree patch is not proof that every current source revision still needs it. The Gitlink alone does not preserve local working-tree modifications. The build helper accepts `-Abi arm64-v8a` and an explicit LiteRT-LM setup; inspect its parameters and required SDKs before running it. Prebuilt hashes establish identity; native provenance/distribution rights still require their own evidence.

## Resolve dependencies and generate code

```sh
flutter pub get --enforce-lockfile
```

Keep `pubspec.lock`. Its resolved package versions require the pinned toolchain even though the broad pubspec SDK lower bound is older. Do not commit machine-specific `.dart_tool`, SDK paths or credentials. Localization generation is enabled by pubspec.

Only when changing database/JSON-generated inputs, regenerate intentionally and review the diff:

```sh
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
```

The build-runner flag removes conflicting generated outputs, so save local work first. Do not run broad generators for a documentation-only change.

## Tests and developer APK

```sh
flutter test
flutter analyze --no-fatal-infos lib test
flutter build apk --debug --target-platform android-arm64
```

The recorded analyzer command reports the existing informational findings without treating them as failures; it does not suppress them or exclude product source. Plain `flutter analyze` can fail on existing infos and can inspect local build/scratch material. Keep the 54 known infos visible and review them separately, as recorded in [Verification](Verification.md).

The debug artifact is normally `build/app/outputs/flutter-apk/app-debug.apk`. Use your own local debug signing. A Play-installed build may have a different signer; do not uninstall, clear data or overwrite its data merely to test. Prefer a separate development device/profile or discuss an explicit migration/test-install decision.

The Android Groovy build files are tracked. Ignored local `.kts` templates may contain stale identifiers; do not use them to infer the real app identity. `de.qtoapp.qto` is the maintainer application ID; forks need their own branding/signing/distribution identity before redistribution.

## Portability

Some native PowerShell scripts use machine-specific SDK and readelf paths. Check these before rebuilding native libraries. See [verification](Verification.md) for the scope of previous builds and tests.
