# MindFlow - Implementation Plan

This document outlines the step-by-step strategy for building MindFlow. It is a living document that tracks technical decisions and deployment phases.

## Phase 0: Specialized Infrastructure (Completed)
- [x] **Agency Agents Integration**:
    - Select 10 specialized expert roles (Mobile, Backend, Database, Security, UI, Reality-Checker, Whimsy, AI Engineer, Senior Dev, Optimization Architect).
    - Convert Agency-Agents roster into Antigravity `SKILL.md` format.
    - Setup workspace-local skills in `.agents/skills/`.
- [x] **Database Foundation**:
    - Implement Drift (SQLite) schema for `Notes`, `Tasks`, `RoutineItems`, `RoutineLogs`, and `EventSuggestions`.
    - Fix absolute path issues in `local.properties` and VS Code settings.
    - Resolve generator issues (`app_database.g.dart`) and analyzer exclusions.
- [x] **GitHub & CI/CD**:
    - Initialize Git, connect to GitHub, and setup `.gitignore` for large binaries.

## Phase 1: Foundation & The Brain (Current)
- [ ] **Native Muscle (C++)**:
    - Integrate `llama.cpp` for local inference.
    - Compile for Windows (dev) and Mobile targets (production).
    - Target Model: Qwen 3.5 0.8B GGUF.
- [ ] **The Bridge (Dart FFI)**:
    - Implement FFI wrapper to send "Messy Notes" to C++.
    - Implement GGUF loading system from `assets/models/`.
    - Setup background isolates for non-blocking AI cleaning.

## Phase 2: Core UI & UX
- [ ] **High-Performance Shell**:
    - Implement the 5-screen navigation (Inbox, Tasks, Notes, Routine, Stats).
    - Base Theme: Dark Mode (Master design).
    - target FPS: 90-120 with smooth micro-animations.
- [ ] **Dynamic Elements**:
    - Background "Electricity/Flow" animation.
    - Whimsical success/error feedback system using @agency-whimsy-injector.

## Phase 3: Offline Features
- [ ] **Data Orchestration**:
    - Connect the AI Inbox suggestions to the database.
    - Implement "Original vs Cleaned" toggle for notes.
    - Routine tracking logic and statistics computation.

## Phase 4: Security & Polish
- [ ] **Security Audit**:
    - Verify offline-first constraints (no unexpected telemetry).
    - Encrypt sensitive database fields.
    - Conduct OWASP check with @agency-security-engineer.
- [ ] **Release Readiness**:
    - Final Reality Check with @agency-reality-checker.
    - Artifact cleanup and documentation finalization.
