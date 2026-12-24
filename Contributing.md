# Contributing to QtO

Start with [README](README.md), [BuildGuide](docs/development/BuildGuide.md) and [Architecture](docs/development/Architecture.md). Android is the active release focus; other-platform source is not a promise of a supported release.

## Propose a focused change

Describe the problem, trigger, expected/observed behavior and smallest proposed correction. Keep confirmed defects separate from design preferences. Preserve existing appearance and intended behavior unless a design change is explicitly agreed. Avoid unrelated formatting, dependency upgrades, generated-code edits and broad file splitting in a bug fix.

For a behavior fix, add a meaningful regression that fails before the fix and passes afterward, then run the relevant suite and analyzer. Explain comments around non-obvious reasons, state ownership, recovery and security boundaries; do not narrate obvious code. Include Android device acceptance evidence when the change concerns lifecycle, permissions, alarms, downloads or native behavior.

## Protect private data

Use synthetic notes, images and configuration. Never commit credentials, real signing material, raw device diagnostics, app backups, private screenshots or personal correspondence. Review both the staged diff and filenames. `.gitignore` does not protect content already tracked or make old history safe.

Run the repository checks before review:

```sh
python3 tool/security/test-repository-protection.py
python3 tool/security/check-repository.py
gitleaks git . --log-opts='--all --full-history' --redact=100 --max-target-megabytes=32 --max-archive-depth=2 --max-decode-depth=3
```

The scanner version/checksum is pinned in `.github/workflows/source-security.yml`. Do not add broad allowlists to obtain a passing scan. Every exception needs a private-context review and a narrow documented reason. Reports and generated fake-credential fixtures stay outside the repository. On Windows, use your installed Python command if it differs from `python3`.

## Build and third-party material

Keep `pubspec.lock`, source/runtime compatibility metadata and required license notices. Native binary changes need exact source/patch/toolchain/provenance and packaging verification. Do not commit local SDKs, generated indexes or downloaded proprietary tooling. Follow [ThirdPartyNotices](ThirdPartyNotices.md) and [RightsInventory](docs/licensing/RightsInventory.md).

## Contribution rights

Original source rights belong to Ali Ajib, 2026. The intended policy is free noncommercial code reuse with separate commercial permission; ordinary app use remains free. No source license has been adopted yet.

Before external code contributions are accepted, agree the applicable incoming-license/commercial-relicensing terms with the maintainer. A pull request is not an automatic copyright assignment, and a DCO alone does not necessarily provide commercial relicensing rights. Include third-party provenance and preserve its original license. Report security defects privately through [Security](Security.md).
