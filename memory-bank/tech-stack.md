# MindFlow - Tech Stack

MindFlow utilizes a high-performance stack for local AI-driven productivity.

## Core Technologies
- **Frontend**: Flutter (Dart)
- **Intelligence Engine**: C++
- **Inference Library**: llama.cpp
- **AI Model**: Qwen 3.5 0.8B GGUF
- **Local Database**: SQLite (via Drift/sqflite)
- **Bridge**: Dart FFI (Foreign Function Interface)

## Development Environment
- **OS**: Windows (Primary), Android/iOS (Target)
- **Language**: Dart (UI/Logic), C++ (AI Inference)
- **Tools**: VS Code, Flutter SDK, CMake (for C++), llama.cpp source.

## Model Details
- **Source**: Qwen 3.5 0.8B (Quantized GGUF format)
- **Location**: `assets/models/qwen_0.8b.gguf`
- **Output**: Structured JSON (cleaned text + detected entities)
