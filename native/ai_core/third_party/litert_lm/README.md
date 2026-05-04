Vendored LiteRT-LM files belong here.

Rules:
- Do not initialize this directory as a nested git repository or submodule.
- Keep headers and prebuilt libraries as plain vendored files.
- First supported ABI in this repo is `arm64-v8a`.

Expected Android layout:

```text
native/ai_core/third_party/litert_lm/
  include/
  c/
  prebuilt/android/arm64-v8a/
    liblitert_lm_c_api.so
```

If LiteRT-LM ships extra dependent `.so` files, place them in the same ABI directory so
`build_native.ps1` can copy them into `android/app/src/main/jniLibs/<abi>/` through the
existing staging and manifest pipeline.
