# `llama.cpp` Vendor Backup

This folder preserves the local `native/ai_core/third_party/llama.cpp` working-tree
state that existed on the MindFlow development machine when the parent repository
still tracked `llama.cpp` as a gitlink without a committed `.gitmodules` file.

## Why this exists

- `native/ai_core/third_party/llama.cpp` is a real Git submodule path in the parent repo.
- The local nested repo contained additional staged and unstaged changes that were not
  part of any pushed main-repo commit.
- A clean checkout without those vendor changes can rebuild different native binaries.

## Backup artifact

- `llama.cpp-local-working-tree-2026-05-22.patch.gz`
- Base submodule commit: `88915cb55c14769738fcab7f1c6eaa6dcc9c2b0c`
- Captures: `git -C native/ai_core/third_party/llama.cpp diff HEAD --binary --full-index`

## Restore flow

1. Initialize the submodule at the recorded base commit.
2. Decompress the patch file.
3. Apply it inside `native/ai_core/third_party/llama.cpp`.

Example:

```powershell
@'
import gzip
import shutil

with gzip.open(
    r"native\ai_core\patches\llama.cpp-local-working-tree-2026-05-22.patch.gz",
    "rb",
) as src, open(r"native\ai_core\patches\llama.cpp-local-working-tree-2026-05-22.patch", "wb") as dst:
    shutil.copyfileobj(src, dst)
'@ | python -

git submodule update --init --recursive native/ai_core/third_party/llama.cpp
git -C native/ai_core/third_party/llama.cpp apply ..\patches\llama.cpp-local-working-tree-2026-05-22.patch
```

The patch is intentionally stored as a compressed tracked artifact so the parent repo
contains a reproducible backup of the local vendor state without vendoring the full
`llama.cpp` tree into MindFlow itself.
