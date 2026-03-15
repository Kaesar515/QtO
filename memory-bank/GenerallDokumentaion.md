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

## Implementation Details
- **Architecture**: Dart for UI/Orchestration, C++ for AI Intelligence.
- **Inference**: llama.cpp with Qwen 3.5 0.8B GGUF.
- **Database**: Drift (SQLite) for local storage.
- **Agent System**: Multi-agent expert roles integrated as local Antigravity skills in `.agents/skills/`.
