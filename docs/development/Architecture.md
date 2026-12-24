# QtO Architecture

QtO is a Flutter Android application with local SQLite persistence and a native C++ AI bridge. This document describes current implementation boundaries, not every idea in historical planning documents.

## Main components

- **UI and state:** Flutter screens/widgets plus Riverpod providers. Notes, tasks, routines, statistics and AI Inbox/chat expose application operations; user confirmation controls suggestion application.
- **Persistence:** Drift repositories and SQLite store notes, immutable originals, refinements, suggestions, jobs and model/runtime state. Imported photos are copied into durable app-private storage before later use.
- **Note processing:** `AiNoteProcessor` queues work, chooses refinement/extraction behavior, handles stale revisions/cancellation/recovery and persists results. Result data belongs in user storage; diagnostics retain only safe structural metadata.
- **Runtime/model management:** `AiRuntimeManager`, managed-model downloader/verifier and platform bridge coordinate catalog identity, trusted paths, exact size/SHA, staging and promotion. Ready is a verified state, not just a completed network transfer.
- **Native inference:** Dart FFI reaches the C++ bridge and backend adapters in `native/ai_core/`. Native libraries and provider sets must match their compatibility/build manifest.
- **Android host:** Platform channels handle reminders/reboot recovery, media/speech integration, model downloads and bounded background work. Release packaging is arm64-v8a.

## One note from capture to review

Consider the Friday meeting in the [README](../../README.md#one-note-four-suggestions). The user can leave the editor as soon as the note is saved. This sequence follows a successful run with local AI enabled and a model ready. It groups the Flutter screens and Riverpod providers together, and shows repository operations at the database boundary.

```mermaid
sequenceDiagram
    actor User
    participant UI as Flutter UI
    participant DB as Drift / SQLite
    participant P as Note processor
    participant R as Runtime manager
    participant M as Native model
    User->>UI: Save the meeting note
    UI->>DB: Store original text
    DB-->>UI: Note saved
    UI->>P: Queue the note by ID
    P-->>UI: Queued
    Note over User,UI: The user can keep writing
    P->>DB: Read queued note and revision
    DB-->>P: Text and revision
    P->>R: Request note processing
    R->>R: Check permit<br/>and device limits
    R->>M: Run Gemma via<br/>FFI and LiteRT-LM
    M-->>R: Model output
    R-->>P: Processing result
    P->>P: Validate and deduplicate suggestions
    P->>DB: Save only if the revision matches
    DB-->>UI: Updated note and pending suggestions
    UI-->>User: Show event and task
    User->>UI: Confirm task
    UI->>DB: Create linked task
```

The [runtime manager](../../lib/ai/application/ai_runtime_manager.dart) requests a permit from the [work scheduler](../../lib/ai/application/ai_work_scheduler.dart). In single-lane mode, waiting chat requests get priority over queued note work at the next available turn. The arrows in the [component diagram](../../README.md#how-i-built-it) represent logical exchanges. A single exchange can involve several native calls.

## When processing cannot finish as planned

Suppose the user changes Friday to Monday while the model is working. Even a well-formed answer about Friday is now obsolete. The [note processor](../../lib/ai/application/ai_note_processor.dart) passes the revision it processed to the repository, which checks it when writing the result.

```mermaid
flowchart TD
    queued["Queued note"] --> guard{"Thermal pause required?"}
    guard -->|Yes| pause["Keep job queued for cooldown"]
    pause -->|Retry when eligible| queued
    guard -->|No| run["Run local inference"]
    run -->|Usable result| validate["Check suggestions and remove duplicates"]
    run -->|Failure| recovery["Apply recovery or failure policy"]
    validate --> revision{"Same note revision?"}
    revision -->|No| discard["Ignore stale result"]
    revision -->|Yes| save["Store refinement and valid suggestions"]
    save --> review{"User confirms a suggestion?"}
    review -->|Yes| apply["Apply the selected action"]
    review -->|No| skip["Leave pending or dismiss"]
```

A [thermal pause](../../lib/ai/application/ai_thermal_policy.dart) delays work. A revision mismatch invalidates a result. An inference failure follows the [failure policy](../../lib/ai/application/ai_failure_policy.dart). In each case the original remains available. The [queue tests](../../test/ai/ai_note_processor_queue_test.dart) and [thermal tests](../../test/ai/ai_thermal_policy_test.dart) exercise these boundaries.

## Data and control boundaries

The original note is preserved when AI output is refined or suggestions are applied. Database transactions and revision checks prevent stale processing from overwriting newer edits. Model bytes are staged and validated before activation; cancellation, process restart and background state are part of recovery behavior.

Inference and photo text extraction use on-device components where supported. Model acquisition uses HTTPS. Optional system speech fallback and an explicitly configured/confirmed content report are separate off-device flows; local AI does not mean that every user action is network-free.

The local database and manual ZIP backups are not encrypted by QtO. Export is an explicit user action. Ordinary diagnostics and explicit raw-note quality-review exports serve different purposes and must not be mixed in public bug reports.

## Contributor reading order

Start with `lib/database/` and the relevant application service, then its tests and platform/native boundary. The largest runtime/processor files need careful state/invariant review; file size is not itself a defect. Generated Drift/localization output and vendored source need different maintenance from handwritten product code.

See [BuildGuide](BuildGuide.md), [Security](../../Security.md), [Verification](Verification.md) and [rights inventory](../licensing/RightsInventory.md). Other-platform source remains included in disclosure/rights review without implying a verified non-Android product release.
