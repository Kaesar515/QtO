# Rights and Distribution Inventory

October 2026 inventory. Ali Ajib owns the original QtO contributions. Third-party components retain their own terms. The table identifies outstanding distribution questions.

| Material | Evidence | Treatment / remaining check |
| --- | --- | --- |
| Original QtO source, tests and documentation | Owner confirmation; current repository | [PolyForm Noncommercial 1.0.0](../../LICENSE) and [additional permission for official builds](../../README.md#license) |
| Dart/Flutter dependencies | `pubspec.lock`; [143-package inventory](DependencyInventory.md) and license-text hashes | Preserve upstream notices; no dependency upgrades in this preparation. `dbus` is MPL-2.0; review any modified covered files and relevant distribution obligations |
| Flutter SDK / generated plugin framework | SDK 3.41.4, Dart 3.11.1; SDK license | Retain Flutter/third-party generated notices; SDK/tool caches are not intended public source artifacts |
| llama.cpp / ggml source and native binaries | Gitlink `88915cb55c14769738fcab7f1c6eaa6dcc9c2b0c`, `.gitmodules`, compressed local patch and native manifest | Upstream MIT notice is required. Verify exact patched-source-to-binary provenance; parent Gitlink alone is insufficient |
| Vendored LiteRT-LM runtime and providers | `native/ai_core/third_party/litert_lm/LICENSE`, vendored README and prebuilt `.so` set | Apache-2.0 runtime license is present. Audit transitive native notices and exact provenance of each prebuilt library before redistribution clearance |
| Android C++ runtime (`libc++_shared.so`) | Native manifest and NDK 28.2.13676358 | Review LLVM/NDK redistribution notices and applicable exception text; an app source license does not replace them |
| kissfft and other native dependencies | Packaged `libkissfft-float.so` and native dependency/build records | Confirm exact source revision/license/copyright notices; do not assume LiteRT-LM's top-level license covers every dependency |
| Gemma 4 E2B LiteRT-LM download | [Pinned model card](https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/blob/9262660a1676eed6d0c477ab1a86344430854664/README.md), source catalog and pinned SHA/size | Pinned card declares Apache-2.0. Preserve exact artifact/model provenance, applicable license/notices and modification metadata; do not apply older Gemma terms indiscriminately |
| Gemma 3 1B LFS model | `assets/models/gemma3-1b-it-int4.litertlm`, catalog SHA-256/size and historical download records | Gemma 3 has separate [Gemma Terms](https://ai.google.dev/gemma/terms). Confirm source/conversion provenance and satisfy terms, notice and recipient obligations before publishing the weight payload. Runtime Apache terms do not settle this |
| Inter and Space Grotesk fonts | `assets/fonts/Inter-OFL.txt`, `SpaceGrotesk-OFL.txt`; font assets in pubspec | Keep the exact OFL and copyright text with source/binary distribution. These are not subject to the owner's commercial code-reuse restriction |
| QtO logos/icons and other original assets | `assets/logo/` and owner-supplied asset history | Owner confirmation covers original contributions; separately verify any source images or third-party components. Apply [BrandUsage](../../BrandUsage.md) independently of the code license |
| Device screenshots/logs/quality reports | `artifacts/`, `test-results/`, historical Git objects and local diagnostic output | Private operational evidence, not automatically public documentation. Review content/metadata; preserve privately and prepare explicit current/history removal decisions |
| Historical vendor backup / embedded web UI | Old branches and `llama.cpp.bak` paths | In scope despite the separate website being excluded. Preserve licenses, inspect obsolete dependencies and avoid misrepresenting it as a shipped Android server |
| Other-platform folders, scripts, generated/build output | Whole-repository inventory | Review retained/public material and ownership; ignore local build/SDK caches by default. No Windows/iOS feature implementation or release certification is implied |

## Distribution rules

- Classify each item as original, third-party, generated from licensed input, or private evidence. Keep version, upstream URL, hash, modifications and notice requirements with the classification.
- Native file hashes establish identity, not authorship, a reproducible build or redistribution permission.
- A public repository may expose LFS payloads and historical copies even if the model is not bundled by pubspec. Review GitHub LFS/source-archive behavior and every retained ref before changing visibility.
- Exact upstream license text controls. No owner commercial agreement can remove third-party rights or obligations.

See [ThirdPartyNotices](../../ThirdPartyNotices.md) for repository notice locations. This inventory is evidence and a decision record, not a blanket legal clearance.

## Android build and Maven dependency evidence

[AndroidDependencyInventory.json](AndroidDependencyInventory.json) records Gradle 8.13, declared plugin versions and resolved releaseRuntimeClasspath coordinates from the successful 2026-10-20 offline Gradle dependency report. This complements the 143 pub packages; Maven license texts, plugin and native transitive redistribution obligations still require review. A resolved dependency tree alone is not license clearance. Dependabot monitoring covers pub, Android Gradle and GitHub Actions roots.

Official Google/Maven Central/Flutter POM metadata was checked on 2026-10-22 for all 125 selected Android nodes: 117 directly declare license metadata; eight do not. Exact POM URLs/SHA-256/declarations are recorded in the JSON inventory. Parent-inherited and Flutter SDK/engine notices, complete license texts and redistribution compatibility remain explicit checks; no missing POM cache is treated as absence of a license. The release dependency graph includes nodes filtered from final Android ABI packaging, so it is broader than the shipped APK library list.

[NativeArtifactInventory.json](NativeArtifactInventory.json) lists all 20 packaged-input native files by ABI, size, SHA-256, component group and source-correspondence status. The arm64 libc++ file matches the local NDK 28.2.13676358 distribution exactly; NDK NOTICE/NOTICE.toolchain and component-specific upstream notices still require the documented redistribution treatment. A matching library hash alone does not relicense the QtO bridge or its dependencies.
