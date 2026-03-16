# Android Build Architecture & Gradle Resolution Guide

## Executive Summary
This document details the architectural transition from a **Mixed Native Build** (Gradle + CMake) to a **Clean Precompiled Architecture** (Standalone NDK + Prebuilt .so). This shift was necessitated by persistent ABI conflicts, uncontrollable 32-bit build triggers (armeabi-v7a), and extremely slow iteration cycles caused by the massive `llama.cpp` codebase.

---

## 1. The Problem: "The Gradle-CMake Loop of Death"

### The Symptoms
- **ABI Mismatch**: Even with `abiFilters "arm64-v8a"`, Gradle would repeatedly trigger `armeabi-v7a` builds.
- **NEON Compilation Errors**: `llama.cpp` uses ARMv8-specific FP16 intrinsics (`vld1q_f16`). When the build system incorrectly targeted `armeabi-v7a` (ARMv7), Clang would fail because these instructions do not exist in that architecture.
- **Caching Hallucinations**: Deleting `build/` and `.cxx/` often failed to stop Gradle from attempting to rebuild stale native targets, likely due to Gradle Daemon persistence.
- **Flutter Wrapper Blindness**: Flutter's `assembleRelease` command frequently failed to find the generated APK because custom native configurations shifted the output path from `build/app/outputs/flutter-apk/` to `android/app/build/outputs/apk/release/`.

---

## 2. The Solution: Clean Architecture (Precompiled)

The solution was to **completely decouple** the C++ compilation from the Flutter/Gradle build process.

### Step A: Manual NDK Compilation (`build_native.ps1`)
We bypass Gradle's native integration. We use a dedicated PowerShell script that talks directly to the Android NDK Toolchain.

**Advantages:**
- **Absolute ABI Control**: We pass `-DANDROID_ABI=arm64-v8a` directly to CMake. No ambiguity.
- **Optimization Flags**: We can force specific AI performance flags:
  - `GGML_CPU_AARCH64=ON` (Activates ARM64 SIMD hardware acceleration).
  - `GGML_OPENMP=OFF` (Prevents threading conflicts with modern phone processors).
- **Compilation Speed**: Native code is compiled **once**. It is never recompiled unless the C++ code itself changes.

### Step B: The JNI Bridge (`jniLibs`)
Instead of Gradle building the C++, we place the resulting `libmindflow_ai.so` into:
`android/app/src/main/jniLibs/arm64-v8a/`

Gradle treated this as a standard prebuilt asset, simplifying the APK packaging process significantly.

### Step C: Purging Gradle Native Hooks
We removed all `externalNativeBuild` blocks from `build.gradle`. Gradle's only responsibility is now:
1. Compiling Kotlin/Java.
2. Compiling Dart (via Flutter).
3. Packaging the APK containing the prebuilt `.so` and the AI Model.

---

## 3. General Gradle & Flutter Build Pitfalls

When building complex mobile apps with native C++ components, follow these rules to avoid "Build Hell":

### I. Cache Elimination
PowerShell's `Remove-Item` often fails on `.cxx` or `.gradle` because of file locks. Always use a force-command if build inconsistencies persist:
```powershell
cmd /c "rmdir /s /q android\app\.cxx & rmdir /s /q android\app\build & rmdir /s /q android\.gradle"
```

### II. APK Location Mismatch
If `flutter build apk` says it "failed to produce an APK," **do not believe it immediately**.
Flutter expects a standard path. Native configurations often push the APK here instead:
`C:\NoteAppProject\android\app\build\outputs\apk\release\app-release.apk`
Always check the standard Android output directory before assuming a build failure.

### III. The Architecture Split Rule
For heavy libraries (AI, Video Engines, Math cores), **never** let Gradle handle the CMake build in a production project.
- **Gradle**: Best for dependency management and UI code.
- **Standalone CMake**: Best for low-level C++ performance and strict architecture control.

---

## 4. Current Configuration Reference

- **Target ABI**: `arm64-v8a` (64-bit ARM)
- **NDK Version**: `28.2.13676358`
- **Primary Tool**: `native/ai_core/build_native.ps1`
- **Library Name**: `libmindflow_ai.so`
- **Output APK**: `android/app/build/outputs/apk/release/app-release.apk`
