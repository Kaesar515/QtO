# MindFlow - Build Guide

This guide outlines the technical approach for building MindFlow using the **Dart + C++** gold standard.

## Technical Strategy

### 1. Flutter (Dart) - The Frontend
- Handles the UI, animations, and user interactions.
- Manages the local database (Drift/SQLite).
- Communicates with the C++ backend via Dart FFI.

### 2. llama.cpp (C++) - The AI Engine
- High-performance inference engine for Qwen 3.5 0.8B.
- Runs locally on the phone's CPU/GPU.
- **Clean Architecture**: Compiled as a standalone shared library (`.so` for Android, `.dll` for Windows) via manual NDK/CMake scripting. This avoids Gradle-induced recompile lag and 32-bit compatibility issues.

### 3. Dart FFI - The Bridge
- Minimal crossing count: Bundle multiple requests into single FFI calls where possible.
- Use isolates for FFI calls to prevent UI jank.

## Development Workflow
1. **Model Loading**: Load the GGUF model from `assets/models/` into C++ memory via llama.cpp.
2. **Text Processing**: Send "Messy Note" text to C++.
3. **Structured Output**: AI generates JSON with cleaned text and detected entities (tasks, events, routine).
4. **UI Update**: Dart receives the JSON and updates the UI state.

## Performance Targets
- **UI Smoothness**: 90-120 FPS.
- **Inference Speed**: Instant or near-instant for small models.
- **Battery Impact**: Minimized by using C++ directly.

## The full guide of the app 

### 1) Final stack decision
- **Flutter**: UI, navigation, state.
- **Dart FFI**: Native path bridge.
- **C/C++**: AI runtime (llama.cpp/GGUF), parsing helpers.
- **SQLite + Drift**: Local SQL storage.
- **Platform Channels**: Platform-specific (Calendar, Notifications, File Access).
- **Inference Model**: Qwen 3.5 0.8B (GGUF quantized).

### 2) MVP Focus
- **Core Loop**: Messy note -> Auto-refine -> Suggestion review -> Confirmation.
- **Sections**: Notes, Tasks, Routine, Inbox (suggestions).

### 3) Layered Architecture
1. **Presentation**: Flutter screens, widgets, providers.
2. **Domain**: Use cases, suggestion pipeline.
3. **Data**: Repositories, SQLite, File System.
4. **Interop**: FFI bridge, Platform channels.
5. **Native Core**: C ABI wrapper, C++ Core, llama.cpp adapter.

### 4) Project Structure
- `lib/features/`: notes, tasks, routines, inbox, statistics.
- `lib/ai/`: orchestrator, prompt builder, ffi bridge.
- `lib/database/`: app_database, daos.
- `native/ai_core/`: C++ source, CMakeLists.txt.
- `assets/prompts/`, `model_assets/`: models and manifests.

### 5) Database Schema
- **Tables**: `notes`, `tasks`, `routine_items`, `routine_logs`, `event_suggestions`, `ai_jobs`, `ai_suggestions`, `attachments`.

### 6) Implementation Phases
1. **Phase 1: Shell**: Flutter navigation, screens placeholder.
2. **Phase 2: Local Data**: Notes/Tasks CRUD without AI.
3. **Phase 4: C++ Native Core**: C ABI, FFI binding (mock AI first).
4. **Phase 5: AI Integration**: Real llama.cpp runtime.
5. **Phase 6: Model Manager**: Manifests, health checks, updates.

### 7) Model Update System
- Signed manifests, sharded weights (for MLC) or binary-delta/full replacement (for GGUF).
- Rollback support: keep previous version until health check passes.

### 8) Build Notes
- **Clean Architecture Preferred**: Never link C++ sources directly in `build.gradle`. Always use the `native/ai_core/build_native.ps1` script to precompile for the specific target ABI.
- **Android Targets**: Strictly `arm64-v8a` for physical devices and `x86_64` for emulators. Do not support 32-bit ABIs (`armeabi-v7a`) as they lack modern NEON support required by `llama.cpp`.
- **FFI Hook**: Prebuilt libraries are deposited into `android/app/src/main/jniLibs/<ABI>/` to be automatically bundled by the Flutter Gradle plugin.
- **iOS Later**: Stable C ABI makes porting easier.


## The full guide of the app 

1) Final stack decision
For your case, the best stack is:
Flutter for UI, navigation, state, and cross-platform structure
Dart FFI for the heavy native path
C/C++ for AI runtime, parsing helpers, and performance-critical code
SQLite + Drift for local SQL storage
Platform channels / Pigeon only for things that are truly platform-specific:
calendar
notifications
permissions
file access
background hooks
Qwen 3.5 0.8B as an on-device model, but not in raw Hugging Face format inside the app; convert it to a mobile-friendly runtime format first
Android first, iPhone later
Antigravity / Firebase Studio / IDE of choice for editing if you like it, but for native C/C++ and mobile build pain, you will still want Android Studio and later Xcode nearby. That part is unavoidable; the machine spirits demand tribute.
My recommendation for version 1:
Flutter stable
Flutter 3.38+, preferably current stable
package_ffi style native binding
drift + SQLite
local-first app
llama.cpp + GGUF for first Android prototype because you explicitly want C/C++ and that path matches your preference best
later, if needed, test MLC-LLM for stronger mobile GPU-focused deployment and easier shard-based updates

2) What the app should be in version 1
Your own product idea is already strong, but it needs discipline.
MVP behavior
The app should do only this at first:
user writes a messy note
note is saved immediately
AI runs automatically in background
AI creates:
refined note
labels/category
suggestions for task / routine / event
user confirms suggestions later from:
the note itself
a badge/indicator
an Inbox/Notifications section
The AI should not automatically create external actions like task/calendar entries without confirmation. It should refine automatically, but confirm structure-changing actions later. That is the correct UX and trust model.
MVP sections
Build these first:
Notes
Tasks
Routine
Inbox for pending AI suggestions
Leave these for later:
full sync across devices
full internal calendar
advanced analytics
voice
big assistant chat
image understanding
collaboration

3) Architecture you should use
Use this 5-layer structure:
Presentation layer
Flutter screens
widgets
controllers / Riverpod providers / view models
Domain layer
use cases
rules
note parsing flow
suggestion pipeline
Data layer
repositories
local SQL
optional remote sync later
Interop layer
FFI bridge to C/C++
platform channel bridge for Android/iOS services
Native core
C ABI wrapper
C++ business/performance code
AI runtime adapter
That layered split is exactly what the architecture file recommends: Flutter UI/state, domain services, repositories, native compute core, and platform services kept separate.

4) Better UML diagram
Here is a cleaner version for your actual app, not the generic one.
Component diagram
flowchart TB
    subgraph FlutterApp["Flutter App"]
        UI["Screens / Widgets"]
        VM["ViewModels / Riverpod Providers"]
        UC["Use Cases"]
        REPO["Repositories"]
        BRIDGE["Interop Facade"]
    end

    subgraph Native["Native Core"]
        CAPI["C ABI Wrapper"]
        CORE["C++ Core Logic"]
        AI["LLM Runtime Adapter"]
        PARSER["Fast Rule Parser / Command Detector"]
    end

    subgraph Platform["Platform Services"]
        CAL["Calendar Bridge"]
        NOTI["Notifications"]
        PERM["Permissions"]
        FILES["File / Asset Access"]
        BG["Background Tasks"]
    end

    subgraph LocalData["Local Storage"]
        DB["SQLite / Drift"]
        FS["App Files / Photos / Model Files"]
        META["Model Manifest / Active Version"]
    end

    subgraph Cloud["Optional Cloud Later"]
        API["Supabase / Postgres / Sync"]
        CDN["Model Metadata / Asset Delivery"]
    end

    UI --> VM
    VM --> UC
    UC --> REPO
    UC --> BRIDGE

    REPO --> DB
    REPO --> FS

    BRIDGE --> CAPI
    CAPI --> CORE
    CORE --> AI
    CORE --> PARSER

    BRIDGE --> CAL
    BRIDGE --> NOTI
    BRIDGE --> PERM
    BRIDGE --> FILES
    BRIDGE --> BG

    AI --> FS
    AI --> META

    REPO --> API
    META --> CDN

Domain/class diagram
classDiagram
    class Note {
      +String id
      +String originalText
      +String refinedText
      +DateTime createdAt
      +DateTime updatedAt
      +List<String> labels
      +NoteType detectedType
      +String? linkedTaskId
      +String? linkedRoutineId
      +String? linkedEventSuggestionId
      +bool hasPendingSuggestions
      +int aiStatus
    }

    class Task {
      +String id
      +String sourceNoteId
      +String title
      +String details
      +DateTime? dueDate
      +TaskStatus status
      +String category
    }

    class RoutineItem {
      +String id
      +String sourceNoteId
      +String title
      +String details
      +String repeatPattern
      +DateTime? lastCompletedDate
      +int streak
    }

    class EventSuggestion {
      +String id
      +String sourceNoteId
      +String title
      +DateTime? startAt
      +DateTime? endAt
      +bool confirmedToCalendar
    }

    class AiSuggestion {
      +String id
      +String noteId
      +SuggestionType type
      +String payloadJson
      +double confidence
      +SuggestionStatus status
    }

    class AiJob {
      +String id
      +String noteId
      +String modelVersion
      +JobStatus status
      +DateTime queuedAt
      +DateTime? finishedAt
      +String? error
    }

    Note --> "0..*" AiSuggestion
    Note --> "0..1" Task
    Note --> "0..1" RoutineItem
    Note --> "0..1" EventSuggestion
    Note --> "0..1" AiJob

This matches your own product logic: note keeps original + refined text, extracted suggestions stay separate, and the user confirms later through popup/inbox rather than the AI silently mutating the app state.

5) File system and project structure
This is the structure I recommend.
messy_mind_app/
├─ android/
├─ ios/
├─ lib/
│  ├─ app/
│  │  ├─ app.dart
│  │  ├─ router/
│  │  ├─ theme/
│  │  └─ startup/
│  │
│  ├─ core/
│  │  ├─ constants/
│  │  ├─ errors/
│  │  ├─ logging/
│  │  ├─ utils/
│  │  ├─ extensions/
│  │  └─ services/
│  │
│  ├─ features/
│  │  ├─ notes/
│  │  │  ├─ data/
│  │  │  │  ├─ datasources/
│  │  │  │  ├─ models/
│  │  │  │  ├─ mappers/
│  │  │  │  └─ repositories/
│  │  │  ├─ domain/
│  │  │  │  ├─ entities/
│  │  │  │  ├─ repositories/
│  │  │  │  └─ usecases/
│  │  │  └─ presentation/
│  │  │     ├─ screens/
│  │  │     ├─ widgets/
│  │  │     └─ providers/
│  │  │
│  │  ├─ tasks/
│  │  ├─ routines/
│  │  ├─ inbox/
│  │  ├─ calendar_bridge/
│  │  ├─ photos/
│  │  └─ statistics/
│  │
│  ├─ ai/
│  │  ├─ domain/
│  │  │  ├─ entities/
│  │  │  └─ usecases/
│  │  ├─ application/
│  │  │  ├─ ai_orchestrator.dart
│  │  │  ├─ prompt_builder.dart
│  │  │  ├─ suggestion_mapper.dart
│  │  │  └─ command_detector.dart
│  │  ├─ infrastructure/
│  │  │  ├─ ffi/
│  │  │  │  ├─ ai_bindings.dart
│  │  │  │  ├─ ai_bridge.dart
│  │  │  │  └─ ffi_models.dart
│  │  │  ├─ runtime/
│  │  │  │  ├─ local_ai_engine.dart
│  │  │  │  ├─ model_manager.dart
│  │  │  │  ├─ model_manifest.dart
│  │  │  │  └─ model_healthcheck.dart
│  │  │  └─ dto/
│  │  └─ presentation/
│  │     └─ providers/
│  │
│  ├─ database/
│  │  ├─ app_database.dart
│  │  ├─ tables/
│  │  ├─ daos/
│  │  ├─ migrations/
│  │  └─ seeds/
│  │
│  ├─ platform/
│  │  ├─ notifications/
│  │  ├─ calendar/
│  │  ├─ permissions/
│  │  ├─ file_access/
│  │  └─ background/
│  │
│  └─ main.dart
│
├─ native/
│  ├─ ai_core/
│  │  ├─ CMakeLists.txt
│  │  ├─ include/
│  │  │  ├─ ai_api.h
│  │  │  ├─ ai_types.h
│  │  │  └─ ai_errors.h
│  │  ├─ src/
│  │  │  ├─ ai_api.cpp
│  │  │  ├─ engine/
│  │  │  ├─ parser/
│  │  │  ├─ tokenizer/
│  │  │  ├─ utils/
│  │  │  └─ adapters/
│  │  │     ├─ llama_adapter.cpp
│  │  │     └─ mlc_adapter.cpp
│  │  └─ tests/
│  │
│  └─ third_party/
│
├─ assets/
│  ├─ images/
│  ├─ icons/
│  ├─ prompts/
│  └─ seed_data/
│
├─ model_assets/
│  ├─ manifests/
│  ├─ bundled/
│  └─ downloaded/
│
├─ scripts/
│  ├─ convert_model/
│  ├─ package_model/
│  ├─ sign_manifest/
│  └─ ci/
│
├─ test/
├─ integration_test/
├─ pubspec.yaml
└─ README.md

Why this structure is right
lib/features/* keeps product features separate
lib/ai/* keeps AI orchestration out of note UI spaghetti
native/ai_core keeps all C/C++ together
model_assets/ separates bundled models from downloaded updates
database/ is centralized because Notes, Tasks, Routine, Inbox all share the same DB
That avoids the classic mobile-app swamp where every file becomes “service_final_v2_real.dart”. A tragic ecosystem.

6) Database design
Use SQLite locally as source of truth. The architecture document strongly recommends local embedded SQL and suggests sqlite3 or sqflite, with drift as the best ergonomic layer for Flutter SQL work. For your app, I would choose:
Drift + SQLite
one DB for all core app data
file system for photos and model files
database stores paths and metadata, not giant binary blobs unless needed
Main tables
notes
tasks
routine_items
routine_logs
event_suggestions
ai_jobs
ai_suggestions
attachments
model_versions
settings
Minimal schema idea
notes
- id
- original_text
- refined_text
- created_at
- updated_at
- detected_type
- labels_json
- has_pending_suggestions
- ai_status

tasks
- id
- source_note_id
- title
- details
- due_at
- status
- category

routine_items
- id
- source_note_id
- title
- details
- repeat_pattern
- created_at
- archived

routine_logs
- id
- routine_item_id
- day_key
- completed
- completed_at

event_suggestions
- id
- source_note_id
- title
- start_at
- end_at
- confirmed_to_calendar

ai_jobs
- id
- note_id
- model_version
- status
- started_at
- finished_at
- error_message

ai_suggestions
- id
- note_id
- suggestion_type
- payload_json
- confidence
- status

attachments
- id
- note_id
- file_path
- mime_type
- created_at

model_versions
- id
- version
- runtime_type
- manifest_path
- local_path
- is_active
- health_status


7) Step-by-step build guide
Phase 0 — lock the rules before coding
Decide these first:
Android-first
local-first
no device sync in MVP
AI refines automatically
AI suggestions require confirmation
no full internal calendar
no giant chat assistant
no voice in v1
This matches the product file’s MVP logic.

Phase 1 — create the Flutter shell
Goal
Get a working app skeleton with navigation and placeholder screens.
Build
Create:
Splash / startup
Notes screen
Tasks screen
Routine screen
Inbox screen
Settings screen
Add now
theme
light/dark mode
router
state management
dependency injection
logging
error boundary
Recommendation
Use:
go_router
flutter_riverpod
freezed
json_serializable
drift
path_provider

Phase 2 — local data first
Goal
Make the app fully usable without AI.
Build:
create note
edit note
list notes
create manual task
today/week/day task views
move task to another day
routine create/check/reset
inbox placeholder
The product file is very clear that the app should already feel useful with Notes, Tasks, Routine, original/refined toggle, task date movement, and event suggestion flow.

Phase 3 — implement the rule-based parser first
Before the LLM, build a small parser.
Why
Not everything needs a model. Your own doc says:
command endings can be rule-based
simple extraction can start with rules
use AI only where it adds real value
Build in Dart or C++
Start with:
command detector:
ai make task
ai make event
ai label idea
ai add to calendar
date keyword detector
rough category hints
note splitting by bullets/commas/new lines
Result
This gives you:
faster MVP
fallback when AI fails
cheaper inference
easier testing

Phase 4 — create the C/C++ native core
This is the important part.
The architecture file recommends:
Dart FFI for native compute
stable C ABI
extern "C" wrapper over C++ code
coarse functions like init, load_model, infer, free_handle, get_last_error
opaque handles instead of passing complex structs directly
Your native API should look like this
// ai_api.h
#ifdef __cplusplus
extern "C" {
#endif

typedef void* ai_handle_t;

int ai_init(ai_handle_t* out_handle);
int ai_shutdown(ai_handle_t handle);

int ai_load_model(ai_handle_t handle, const char* model_path, const char* config_json);
int ai_unload_model(ai_handle_t handle);

int ai_process_note(
    ai_handle_t handle,
    const char* input_text,
    const char* options_json,
    char** output_json
);

void ai_free_string(char* str);
const char* ai_last_error(ai_handle_t handle);

#ifdef __cplusplus
}
#endif

Output format
Return structured JSON like:
{
  "refined_text": "Ask the professor about the database project on Tuesday",
  "detected_type": "mixed",
  "labels": ["study"],
  "suggestions": [
    {"type":"task","title":"Ask professor about database project","confidence":0.91},
    {"type":"task","title":"Finish API task","confidence":0.84}
  ]
}

Do not return prose blobs if you can avoid it. Structured output saves you from later pain.

Phase 5 — connect FFI to Flutter
Build
Create:
ai_bindings.dart
ai_bridge.dart
local_ai_engine.dart
Important rule
Never run heavy FFI calls on the UI thread. Use isolates / background execution model. The architecture doc explicitly warns FFI is high-throughput but you still must avoid blocking the UI.
Flow
user saves note
note inserted into SQLite immediately
ai_jobs row created with queued
background worker picks the job
FFI calls C++ engine
output parsed
DB updated:
refined_text
ai_suggestions
has_pending_suggestions = true
Inbox badge updated
notification optionally shown
This directly matches your product flow.

Phase 6 — choose the AI runtime
You asked specifically about Qwen 3.5 0.8B, C/C++, and updateability.
Best first choice: llama.cpp + GGUF
Why:
strong C/C++ fit
easiest match to your preference
simpler Android-first prototype
good CPU path
supports Vulkan/Metal/NEON in the broader architecture discussion
easier mental model for first prototype
Better long-term mobile packaging candidate: MLC-LLM
Why:
designed for mobile deployment
Android/iOS packaging flow
sharded weights, which is excellent for incremental updates
better future story if you want smarter model version delivery
My recommendation
Do this:
Prototype with llama.cpp
design your native adapter behind an interface
later test MLC adapter
keep runtime swappable
Example adapter split in C++:
AIEngine
├─ LlamaCppAdapter
├─ MlcAdapter
└─ MockAdapter

That way your Flutter app does not care which runtime is underneath.

Phase 7 — how to add the AI into files and make it work
This is the important bit.
What goes where
In Flutter
You store:
note text
AI job status
suggestion objects
active model version metadata
In native/C++
You store:
runtime loading logic
inference
output formatting
maybe some rule parser helpers
In app file storage
You store:
model file(s)
manifest
health check result
active model pointer file
AI processing pipeline
User writes note
-> save note to SQLite immediately
-> create ai_job
-> background worker calls AI bridge
-> native engine loads active model
-> process note
-> return structured JSON
-> app writes refined text + suggestions to DB
-> note gets badge
-> inbox gets pending item
-> user confirms later

Important UX rule
Suggestions should not be injected directly into note text. They stay in:
popup
badge
Inbox
suggestion panel
That is exactly what your product file says.

Phase 8 — model packaging and update system
The architecture file is very explicit here:
treat AI as a native subsystem
update assets/data, not executable app code
use signed metadata
keep rollback
Android: use asset delivery / downloadable assets
iOS later: use Apple-hosted/on-demand asset style flows
verify before activation
keep previous working version until health check passes
Simple buildable update design
Use this directory layout inside app storage:
/app_data/models/
├─ active.json
├─ manifests/
│  ├─ qwen-3.5-0.8b-v1.manifest.json
│  └─ qwen-3.5-0.8b-v2.manifest.json
├─ versions/
│  ├─ qwen-3.5-0.8b-v1/
│  │  ├─ model.gguf
│  │  ├─ tokenizer.json
│  │  └─ config.json
│  └─ qwen-3.5-0.8b-v2/
│     ├─ model.gguf
│     ├─ tokenizer.json
│     └─ config.json
└─ temp/

active.json
{
  "active_version": "qwen-3.5-0.8b-v1",
  "runtime": "llama_cpp",
  "model_path": "/app_data/models/versions/qwen-3.5-0.8b-v1/model.gguf",
  "manifest_path": "/app_data/models/manifests/qwen-3.5-0.8b-v1.manifest.json"
}

Update flow
app checks remote metadata
sees new version
downloads manifest
verifies signature
downloads changed assets
verifies hashes
runs health check:
can load model?
tiny test inference works?
if healthy:
update active.json
keep old version for rollback
if broken:
stay on old version
That is the sane way. Tiny goblins of app-store policy dislike “download new code and hope.” Asset update with verification is the correct road.
Best update format choice
If using MLC, sharded weights are naturally better for incremental updates
If using GGUF, updates are harder because it is often one big file; you may need full replacement or your own chunking/binary-delta strategy
So:
Prototype: GGUF
Scalable updates later: consider MLC

9) Android native build notes
The architecture file already gives the right path:
use Android NDK
use CMake
link through Gradle external native build
build per ABI
package .so libs per architecture
Android-first ABI set
For your first Android version, support only:
arm64-v8a
Do not start with all ABIs unless needed.
Keep it simpler.
Later add:
armeabi-v7a
x86_64 for emulator/testing if needed

10) iPhone later
When you move to iPhone:
keep Flutter UI the same
keep FFI interface stable
wrap C++ with ObjC++/Swift bridge if needed
package compiled native binary as XCFramework if distributing that way
That is why the stable C ABI matters now. Future-you will either thank present-you or curse him in several languages.

11) Exact feature build order
Build in this order:
Sprint 1
Flutter app shell
navigation
Notes screen
local note create/edit/list
SQLite/Drift schema
Sprint 2
Tasks section
Today / Week / Pick Day
reschedule task
Routine section
routine daily reset
Sprint 3
command detector
parser rules
Inbox screen
suggestion badge model
local notifications
Sprint 4
native C/C++ library skeleton
C ABI
FFI binding
mock AI output first
Sprint 5
integrate real local model runtime
process note in background
save refined text + suggestion rows
Sprint 6
event suggestion
open native calendar creation screen
photo attachment support
Sprint 7
model manager
active model pointer
manifest format
local model health check
Sprint 8
downloadable model update flow
signature verification
rollback
Sprint 9
performance tuning
memory tuning
crash handling
packaging cleanup
This sequence follows both files closely: architecture first, foundation, native core, data layer, AI integration, then secure updates.

12) Tech you forgot and should include
Yes, there are a few pieces you should not forget:
State management: Riverpod
Code generation: build_runner, freezed, json_serializable
DB migrations: Drift migrations
Background task strategy
Notification service
File storage abstraction
Permissions layer
Model manager
Crash logging
Analytics later, not now
Feature flags
Benchmarking tools for inference
Golden rule tests for AI output parsing
Health checks for model activation
CI/CD
signing and artifact verification
The architecture doc also strongly pushes CI/CD and signed artifacts once you get serious.

13) Final recommendations
Best practical choice for you now
Use this:
Flutter stable
Flutter 3.38+
Android first
Riverpod
Drift + SQLite
Dart FFI
C ABI wrapper over C++
llama.cpp + GGUF for first local prototype
Inbox-based confirmation flow
Photos as attachments only, no image AI yet
Calendar through native calendar creation screen
Model manager with manifest + rollback design from day one
Do not do this yet
sync across devices
internal calendar engine
giant assistant chat
voice pipeline
web search
advanced multi-agent AI circus
complex image understanding
That stuff is where many projects go to die wearing expensive architecture diagrams.
If you want, the next useful step is for me to turn this into a real implementation blueprint with:
exact Drift tables,
exact Flutter folder starter files,
exact C ABI headers,
exact FFI Dart wrapper skeleton,
and a first pubspec.yaml dependency list.

