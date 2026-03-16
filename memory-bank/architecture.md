# MindFlow - Architecture

The system is split into two primary layers: the **UI/Orchestration Layer (Dart)** and the **Intelligence Layer (C++)**.

## System Diagram
```mermaid
graph TD
    A[Flutter UI] -- Dart FFI --> B[libmindflow_ai.so]
    B -- Loaded from jniLibs --> C[Qwen 3.5 0.8B GGUF]
    C --> B
    B -- JSON Response --> A
    A --> D[(Local SQLite/Drift)]
    D --> A
```

## Core Components

### 1. UI Layer (Dart/Flutter)
- **State Management**: Handles the five-screen navigation (Inbox, Tasks, Notes, Routine, Stats).
- **Data Persistence**: Local SQLite using Drift for offline-first storage.
- **FFI Service**: Manages the lifecycle of the C++ intelligence bridge.

### 2. Intelligence Layer (C++)
- **llama.cpp**: The core engine for model inference.
- **Custom Wrapper**: Exposes simple C-style functions for Dart to call.
- **Prompt Templates**: Manages system prompts to ensure structured JSON output.

## Data Flow: Note Processing
1. **Capture**: User enters text in `NotesScreen`.
2. **Initial Save**: Original text and a placeholder title are saved immediately to local SQLite.
3. **Dispatch**: Content is sent to `AiOrchestrator` (calls the background isolate).
4. **Inference**: C++ `process_note` generates refined text and title.
5. **Robust Update**: Orchestrator fetches the note by its immutable ID from DB and updates it with AI results.
6. **UI Refresh**: Riverpod stream provider automatically detects DB changes and refreshes the UI.
