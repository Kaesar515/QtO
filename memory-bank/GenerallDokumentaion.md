# General Documentation - MindFlow

## Project Overview
MindFlow is an offline-first, privacy-focused productivity app built with Flutter and C++ (llama.cpp).

## Decision Log

### 2026-03-14: Project Renaming and SDK Resolution
- **Issue**: Project path `D:\Note app` contained a space, causing build failures with certain Flutter packages.
- **Action**: Renamed the project folder to `NoteAppProject`.
- **Side Effect**: VS Code lost track of the Flutter SDK after the rename.
- **Resolution**: Updated `android\local.properties` and `.vscode\settings.json` to reflect the new project path and point to the bundled SDK. Running verification now.

### 2026-03-15: Agency Agents System Integration
- **Context**: Added a multi-agent system based on the `msitarzewski/agency-agents` specialized expert roles.
- **Action**: 
    1. Cloned the official repository and analyzed the roster.
    2. Selected 10 high-impact agents tailored for MindFlow's tech stack (including AI Engineer, Senior Dev, and Optimization Architect).
    3. Created workspace-scoped skills in `.agents/skills/` following the Antigravity `SKILL.md` standard.
- **Benefit**: Allows the AI agent to "activate" specialized expert modes (e.g., Security, UI, Mobile) for any given task.

### 2026-03-15: AI Engine Integration & Refinement
- **Context**: Transitioned from mock AI to real on-device inference using llama.cpp.
- **Action**:
    1. **Native Core**: Implemented `LlamaAdapter` in C++ with greedy sampling loop. Fixed Ryzen-specific crashes by using stable llama.cpp APIs.
    2. **FFI Bridge**: Updated `ffi_bridge.dart` to support Android `.so` loading and Windows `.dll` paths.
    3. **AI Refinement & JSON Orchestration**:
        - **Logic**: The app now takes a "Messy Note", sends it via FFI to a persistent AI Isolate running `llama.cpp`.
        - **Formatting**: The AI is instructed to return a JSON object with `title` and `cleaned` fields.
        - **Sanitization**: Added a critical step to replace literal newlines (`\n`) in the AI string with escaped newlines (`\\n`) before JSON decoding to prevent `FormatException`.
        - **Database Lifecycle**: Notes are updated directly by ID in the database from the `AiOrchestrator`, ensuring the UI reflects changes immediately without race conditions.
    4. **Lifecycle**: Added idle timeout (sleep mode) and eager initialization to `AiOrchestrator` to optimize battery and UX.
    5. **Formatting**: Refined `SYSTEM_PROMPT` to enforce grammar correction and bullet points. Standardized output to JSON.
    6. **UI Resiliency**: Fixed "Bad state" errors in `notes_screen.dart` by switching from Riverpod state lookups to direct database queries after AI processing, preventing race conditions.
- **Status**: **INCOMPLETE**. While the C++ core is integrated, the AI is failing to generate the requested refined output (titles, grammar) and JSON parsing issues persist. Android build is completely blocked.

### Android Build Challenges (Environment)
- **Problem**: Encountered `jlink.exe` exit code 1 during `assembleDebug`.
- **Root Cause**: Windows drive-crossing issue. Gradle/JDK's `jlink` often fails when source files (SDK/JDK) and build outputs reside on different drive letters (e.g., `C:` vs `D:`).
- **Resolution Path**: User plans to migrate the project root manually to **`C:\projects\MindFlow`** to unify the toolchain pathing and avoid space-related parsing errors.

### 2026-03-16: SDK and CMake Path Adjustment
- **Issue**: Bundled SDK paths in `local.properties` were causing conflicts with user's manual Android Studio installation.
- **Action**: Updated `android/local.properties` to point to `C:\Users\Ali\AppData\Local\Android\Sdk` and CMake `4.1.2`.
- **Status**: **PENDING VERIFICATION**. User needs to test the build.

## Implementation Details
- **Architecture**: Dart for UI/Orchestration, C++ for AI Intelligence.
- **Inference**: llama.cpp with Qwen 3.5 0.8B GGUF.
- **Database**: Drift (SQLite) for local storage.
- **Agent System**: Multi-agent expert roles integrated as local Antigravity skills in `.agents/skills/`.

### 2026-03-16: Android Build Resolution & "Clean Architecture" Transition
- **Context**: The project was blocked by inconsistent Android builds. Gradle was attempting to compile `llama.cpp` for 32-bit `armeabi-v7a` despite 64-bit filters, causing NEON instruction errors.
- **Action**:
    1. **Precompiled Architecture**: Transitioned the project to a "Clean Architecture" where the AI Engine is compiled strictly as a standalone library (`.so`) using a manual NDK script.
    2. **Build Scripting**: Created `native/ai_core/build_native.ps1` to handle ABI selection (`arm64-v8a`, `x86_64`) and optimization flags (`GGML_CPU_AARCH64=ON`).
    3. **Gradle Decoupling**: Removed all `externalNativeBuild` blocks from `android/app/build.gradle` to prevent Gradle from interfering with C++ logic.
    4. **Artifact Relocation**: Discovered that custom native configurations cause Flutter to lose track of the APK. Final artifacts are now manually verified at `android/app/build/outputs/apk/`.
    5. **Multi-Arch Support**: Added `x86_64` support to ensure the app runs flawlessly on modern Android Emulators.
- **Outcome**: Build times reduced from 160s (full recompile) to <1s (prebuilt library linking). Build is now stable and architecture-compliant.
- **Reference**: See [AndroidBuildArchitecture.md](AndroidBuildArchitecture.md) for a technical deep-dive.
