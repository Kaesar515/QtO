# MindFlow - Architecture

The system is split into two primary layers: the **UI/Orchestration Layer (Dart)** and the **Intelligence Layer (C++)**.

## System Diagram
```mermaid
graph TD
    A[Flutter UI] -- Dart FFI --> B[C++ llama.cpp Wrapper]
    B --> C[Qwen 3.5 0.8B GGUF]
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
2. **Dispatch**: Text is sent to a background Dart Isolate.
3. **Inference**: Isolate calls C++ `process_text(char* input)`.
4. **Result**: C++ returns a JSON string containing `{cleaned_text, tasks: [], events: []}`.
5. **Update**: Isolate sends result back to main UI; DB is updated; UI refreshes.
