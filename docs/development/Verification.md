# Android verification

These are historical results from 22 October 2026. I ran the same checks in the development checkout and in a separate source copy to check whether the build depended on files left over from earlier work.

| Check | Result |
| --- | --- |
| Flutter host tests | 932 passed and 2 skipped in each checkout. The skipped tests cover the note editor and settings. |
| Static analysis of lib and test | 54 informational findings, no errors or warnings. |
| Debug APK | Both builds succeeded for arm64-v8a. |
| Native inputs | All 20 libraries matched expected sizes and SHA-256 values. ELF load segments had at least 16 KiB alignment. |

## Repeat the checks

Complete the [build setup](BuildGuide.md) first. Use a fresh checkout for the second run, without copying build outputs or package configuration.

```sh
flutter pub get --enforce-lockfile
flutter test --no-pub --reporter expanded
flutter analyze --no-pub --no-fatal-infos lib test
flutter build apk --debug --no-pub --target-platform android-arm64
```

The isolated build used cached packages and prebuilt native libraries. It succeeded without the historical Gemma 3 model file. These checks do not establish that the native libraries can be rebuilt from scratch or that a signed Play build behaves identically.

## Device checks

On a physical phone, compare a cold start with a second run after the model is loaded. Save a note, edit it while queued, and check which revision receives suggestions. Repeat after locking the screen and after a cooling pause. Record queue delay and inference time separately, without recording note contents.

For interrupted setup, distinguish Android download progress from local file verification. See [model recovery](ModelRecovery.md). For prompt experiments, see [model evaluation](ModelEvaluation.md).
