# QtO Quick Performance Baseline

This folder provides the quick single-run Phase 4 baseline path.

Use it when you want one simple real-device capture covering:
- tab switching
- Notes scrolling
- editor open/close
- drawer/settings open-close

Script:

```powershell
cd C:\NoteAppProject
powershell -ExecutionPolicy Bypass -File .\scripts\perf\capture_non_ai_baseline.ps1
```

Recommended preparation:

```powershell
cd C:\NoteAppProject
flutter clean
flutter pub get
flutter run --profile
```

Artifacts are written to:

```text
artifacts\perf\non_ai_baseline_<timestamp>\
```

Important:
- This is the quick baseline path.
- The more detailed per-flow capture path still lives in:
  - `C:\NoteAppProject\tool\perf\capture_non_ai_android_baseline.ps1`
- The AI-specific contention capture path now also lives in:
  - `C:\NoteAppProject\tool\perf\capture_note_ai_android_contention.ps1`
- Use the quick script first for an overall baseline.
- Use the `tool\perf` script later when you need per-flow evidence.
