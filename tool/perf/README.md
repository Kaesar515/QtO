# QtO Non-AI Android Performance Workflow

This folder owns the repeatable Phase 4 profiling path for the non-AI UI.

## Scope

Use this workflow for:
- cold open to Notes
- tab switching
- Notes scrolling
- Tasks scrolling and expand/collapse
- note/task/routine editor open-close
- Settings plus non-AI import/export/archive dialogs
- Notes / Tasks / Routine menus

Do not use this workflow to judge AI inference speed or model load time.

For AI-active Notes contention, use the dedicated workflow:

```powershell
.\tool\perf\capture_note_ai_android_contention.ps1 -Serial <adb-serial> -PrepareProfileBuild
```

That workflow is specifically for:
- Notes idle scroll with AI unloaded
- Notes scroll during `refine_only_note`
- Notes scroll during `extract_actions`
- tab switching and post-AI Notes scroll

## Why this exists

Phase 4 requires real profile-mode evidence, not debug-mode impressions. The repo now provides:
- a profileable Android `profile` build variant via `android/app/src/profile/AndroidManifest.xml`
- a repeatable artifact capture script
- one baseline summary file per run

That means baseline capture is blocked only by device availability, not by missing process.

## Preconditions

1. Attach one Android phone/tablet with `adb`, or start one Android emulator.
2. Unlock the device and keep the screen awake while capturing.
3. Keep the flow non-AI:
   - do not open AI chat generation
   - do not run backend benchmarks
   - do not include model-loading stress as part of the baseline verdict

## Simplest path

Use one command from the repo root:

```powershell
.\tool\perf\capture_non_ai_android_baseline.ps1 -Serial <adb-serial> -PrepareProfileBuild
```

That command will:
- build the Flutter Android profile APK
- install it on the selected device
- wake the device and check that it is unlocked
- start the baseline capture workflow

If the device is still locked, the script now stops with a clear message instead of launching into a broken hidden-state task snapshot.

## Already-installed profile build

If you already installed a fresh profile build and just want to capture again, run:

```powershell
.\tool\perf\capture_non_ai_android_baseline.ps1 -Serial <adb-serial>
```

## Capture script

Run from the repo root:

```powershell
.\tool\perf\capture_non_ai_android_baseline.ps1 -Serial <adb-serial>
```

## AI contention capture script

Run from the repo root:

```powershell
.\tool\perf\capture_note_ai_android_contention.ps1 -Serial <adb-serial>
```

This script intentionally stays manual at the interaction step, just like the non-AI one, but it focuses on active note-runtime contention instead of general shell/UI smoothness.

If only one device is attached, `-Serial` is optional.

Artifacts are written to:

```text
artifacts/perf/<timestamp>/
```

Each flow gets its own folder with:
- `*.pftrace`
- `gfxinfo.txt`
- `gfxinfo-framestats.txt`
- `meminfo.txt`
- `logcat.txt`

The run root also includes:
- `baseline-summary.md`
- `package-dumpsys.txt`

## Operator notes

- The script is intentionally manual at the interaction step. It starts trace capture, then pauses so the operator can perform exactly one focused flow.
- The first flow force-stops and relaunches QtO automatically so startup capture begins from a clean state.
- The script now checks that the device is awake and unlocked before the relaunch. If the tablet is sleeping or still behind the keyguard, the launch can land in a stopped hidden state and Android may only show a stale snapshot instead of the live Flutter surface.
- The script uses Perfetto plus `gfxinfo` and `meminfo` because Phase 4 is about user-visible smoothness first.
- If later Phase 5 work needs CPU hotspots, add a separate focused `simpleperf` capture on the exact problem flow instead of broad app-wide recording.

## Review checklist after capture

Open each `.pftrace` in Perfetto or DevTools and record:
- whether UI-thread or raster-thread spikes repeat
- whether frame work clusters above the `16ms` budget
- whether jank is isolated to one surface or common across tabs
- whether any specific dialog/menu path is visibly worse than the main tabs

Use `baseline-summary.md` to record:
- pass/fail per flow
- the rough jank pattern
- the file path of the trace that proves it

## Current known blocker

If `adb devices` shows no attached target, Phase 4 cannot produce real baselines yet. In that case:
- do not mark Phase 4 complete
- attach a device later
- rerun this exact workflow instead of inventing a new profiling path
