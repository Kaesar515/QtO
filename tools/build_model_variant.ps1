[CmdletBinding()]
param(
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$UnusedArguments
)

$ErrorActionPreference = 'Stop'

$message = @'
build_model_variant.ps1 is deprecated.

QtO now treats Gemma 4 E2B as the canonical production model, and the old
Qwen asset-switching workflow is intentionally disabled. This script previously
rewrote Dart config and pubspec packaging around Qwen variants, which can
reintroduce the exact model-mismatch regression we are removing.

Do not use this script for the active backend path.
'@

throw $message
