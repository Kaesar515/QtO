# QtO Architecture

QtO is a Flutter Android application with local SQLite persistence and a native C++ AI bridge. This document describes current implementation boundaries, not every idea in historical planning documents.

## Main components

- **UI and state:** Flutter screens/widgets plus Riverpod providers. Notes, tasks, routines, statistics and AI Inbox/chat expose application operations; user confirmation controls suggestion application.
- **Persistence:** Drift repositories and SQLite store notes, immutable originals, refinements, suggestions, jobs and model/runtime state. Imported photos are copied into durable app-private storage before later use.
- **Note processing:** `AiNoteProcessor` queues work, chooses refinement/extraction behavior, handles stale revisions/cancellation/recovery and persists results. Result data belongs in user storage; diagnostics retain only safe structural metadata.
- **Runtime/model management:** `AiRuntimeManager`, managed-model downloader/verifier and platform bridge coordinate catalog identity, trusted paths, exact size/SHA, staging and promotion. Ready is a verified state, not just a completed network transfer.
- **Native inference:** Dart FFI reaches the C++ bridge and backend adapters in `native/ai_core/`. Native libraries and provider sets must match their compatibility/build manifest.
- **Android host:** Platform channels handle reminders/reboot recovery, media/speech integration, model downloads and bounded background work. Release packaging is arm64-v8a.

```mermaid
flowchart LR
  UI[Flutter UI] --> App[Application services]
  App --> DB[(Drift / SQLite)]
  App --> Runtime[AI runtime manager]
  Runtime --> FFI[Dart FFI / C++ adapters]
  Runtime --> Models[Verified app-private model files]
  App --> Android[Android platform bridges]
```

## Data and control boundaries

The original note is preserved when AI output is refined or suggestions are applied. Database transactions and revision checks prevent stale processing from overwriting newer edits. Model bytes are staged and validated before activation; cancellation, process restart and background state are part of recovery behavior.

Inference and photo text extraction use on-device components where supported. Model acquisition uses HTTPS. Optional system speech fallback and an explicitly configured/confirmed content report are separate off-device flows; local AI does not mean that every user action is network-free.

The local database and manual ZIP backups are not encrypted by QtO. Export is an explicit user action. Ordinary diagnostics and explicit raw-note quality-review exports serve different purposes and must not be mixed in public bug reports.

## Contributor reading order

Start with `lib/database/` and the relevant application service, then its tests and platform/native boundary. The largest runtime/processor files need careful state/invariant review; file size is not itself a defect. Generated Drift/localization output and vendored source need different maintenance from handwritten product code.

See [BuildGuide](BuildGuide.md), [Security](../../Security.md), [Verification](Verification.md) and [rights inventory](../licensing/RightsInventory.md). Other-platform source remains included in disclosure/rights review without implying a verified non-Android product release.
