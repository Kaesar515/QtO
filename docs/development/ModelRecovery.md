# Managed AI Models and Recovery

QtO keeps model transfer, integrity verification and activation as separate stages. A completed Android DownloadManager transfer can still need exact size/SHA verification and promotion into app-private storage. A `verifying`/Finishing indicator alone does not establish failure; use elapsed time, byte progress, stage transitions and recovery evidence.

## Expected behavior

- Managed files must match the catalog's accepted identity, exact size and SHA-256 before activation. Do not disable integrity checks to make a model appear Ready.
- One owner coordinates a given model's download/verification. Another model's finishing operation must not block independent model admission.
- Restart recovery can reuse a trusted staged file. Keep staged bytes until verified promotion succeeds; deleting the app or clearing storage destroys evidence and can force another multi-gigabyte transfer.
- LiteRT-LM's native library/provider set and model format must agree. A file extension or successful transfer does not establish runtime compatibility.
- App use without AI remains available. AI model storage and device capabilities determine whether inference can run; Android package compatibility alone is insufficient.

## Diagnose a stalled installation

1. Record the exact APK source/hash/build stamp and model name; package/version alone cannot distinguish several historical test APKs.
2. Check free storage, download versus verification progress, network/metered confirmation and Android background restrictions. Give an active verification time to advance before assuming a loop.
3. Inspect managed-model state and bounded stage/progress events. Distinguish a missing source, duplicate work, a size/SHA mismatch, cross-storage promotion failure and an opaque native initialization error.
4. Preserve the completed download and app data. Use the app's recovery path and a compatible update when possible. Do not uninstall or delete models merely to manufacture a clean test.
5. Share only a redacted, minimized report through the private support process in [Security](../../Security.md). Ordinary diagnostics may include device/file metadata; historical exports and explicit quality-review reports can contain private note content.

## Acceptance checklist

Use synthetic notes on a real arm64 device: first install; interrupted download; restart during Finishing; unrelated second-model admission; cold restart with Ready models; insufficient storage; mismatched/corrupt staging; AI-off interruption; short inference/chat. Record exact artifact identity and observed outcomes. Host tests cover modeled recovery branches; they do not replace physical lifecycle/storage/thermal acceptance.

The historical connected-device repair and the current source-publication verification are separate evidence sets. See [Verification](Verification.md) for what was actually run in this preparation.
