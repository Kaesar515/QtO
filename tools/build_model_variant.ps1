[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('0.8B', '2B')]
  [string]$Model,

  [ValidateSet('debug', 'profile', 'release')]
  [string]$BuildMode = 'release',

  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$modelCatalogPath = Join-Path $repoRoot 'lib\ai\model_catalog.dart'
$pubspecPath = Join-Path $repoRoot 'pubspec.yaml'
$flutterPath = Join-Path $repoRoot 'tools\flutter\bin\flutter.bat'

$models = @{
  '0.8B' = @{
    FileName       = 'Qwen3.5-0.8B-Claude-4.6-Opus-Reasoning-Distilled-Q4_K_M.gguf'
    Label          = 'Qwen 3.5 0.8B Distilled'
    ComparisonKey  = '2B'
  }
  '2B' = @{
    FileName       = 'Qwen3.5-2B-Q4_K_M.gguf'
    Label          = 'Qwen 3.5 2B'
    ComparisonKey  = '0.8B'
  }
}

function Get-ModelInfo {
  param([string]$Key)

  $entry = $models[$Key]
  $path = Join-Path $repoRoot "assets\models\$($entry.FileName)"
  if (-not (Test-Path $path)) {
    throw "Model asset not found: $path"
  }

  return @{
    Key      = $Key
    FileName = $entry.FileName
    Label    = $entry.Label
    Size     = (Get-Item $path).Length
  }
}

function Set-ContentIfChanged {
  param(
    [string]$Path,
    [string]$Content
  )

  $existing = if (Test-Path $Path) { Get-Content -Path $Path -Raw } else { '' }
  if ($existing -ne $Content) {
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
  }
}

function Add-PathEntryIfExists {
  param([string]$Entry)

  if (-not $Entry) {
    return
  }

  if (-not (Test-Path $Entry)) {
    return
  }

  $pathEntries = $env:PATH -split ';' | Where-Object { $_ -ne '' }
  if ($pathEntries -notcontains $Entry) {
    $env:PATH = "$Entry;$env:PATH"
  }
}

$active = Get-ModelInfo -Key $Model
$comparison = Get-ModelInfo -Key $models[$Model].ComparisonKey

$modelCatalogContent = @"
const aiActiveModelName = '$($active.FileName)';
const aiComparisonModelName = '$($comparison.FileName)';

const aiActiveModelLabel = '$($active.Label)';
const aiComparisonModelLabel = '$($comparison.Label)';

const Map<String, int> aiModelExpectedSizes = {
  aiActiveModelName: $($active.Size),
  aiComparisonModelName: $($comparison.Size),
};

const List<String> aiKnownModelNames = [
  aiActiveModelName,
  aiComparisonModelName,
];
"@

Set-ContentIfChanged -Path $modelCatalogPath -Content $modelCatalogContent

$selectedAssetLine = "    - assets/models/$($active.FileName)"
$pubspecLines = Get-Content -Path $pubspecPath
$updatedPubspecLines = New-Object System.Collections.Generic.List[string]
$replacedModelAsset = $false
$replaceableModelAssetPattern = '^\s*-\s+assets/models/Qwen3\.5-(?:0\.8B(?:-[A-Za-z0-9.\-]+)?|2B(?:-[A-Za-z0-9.\-]+)?)-Q4_K_M\.gguf\s*$'

foreach ($line in $pubspecLines) {
  if (-not $replacedModelAsset -and $line -match $replaceableModelAssetPattern) {
    $updatedPubspecLines.Add($selectedAssetLine)
    $replacedModelAsset = $true
    continue
  }

  $updatedPubspecLines.Add($line)
}

if (-not $replacedModelAsset) {
  throw 'Could not find a replaceable model asset line in pubspec.yaml.'
}

$updatedPubspecContent = [string]::Join([Environment]::NewLine, $updatedPubspecLines)
Set-ContentIfChanged -Path $pubspecPath -Content $updatedPubspecContent

Write-Host "Active model set to $($active.Label) ($($active.FileName))."
Write-Host "Comparison model set to $($comparison.Label) ($($comparison.FileName))."
Write-Host "Packaged asset updated in pubspec.yaml."

if ($SkipBuild) {
  Write-Host 'Skipped APK build.'
  exit 0
}

if (-not (Test-Path $flutterPath)) {
  throw "Flutter executable not found at $flutterPath"
}

$env:DART_DISABLE_ANALYTICS = 'true'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:CI = 'true'

Add-PathEntryIfExists -Entry (Join-Path $env:WINDIR 'System32')
Add-PathEntryIfExists -Entry (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0')
Add-PathEntryIfExists -Entry (Join-Path ${env:ProgramFiles} 'PowerShell\7')

$buildFlag = "--$BuildMode"
$variantApkName = "mindflow-$($active.Key)-$BuildMode.apk"
$defaultApkPath = Join-Path $repoRoot "build\app\outputs\flutter-apk\app-$BuildMode.apk"
$variantApkPath = Join-Path $repoRoot "build\app\outputs\flutter-apk\$variantApkName"

Push-Location $repoRoot
try {
  & $flutterPath build apk $buildFlag
  if ($LASTEXITCODE -ne 0) {
    throw "Flutter build failed with exit code $LASTEXITCODE."
  }
}
finally {
  Pop-Location
}

if (-not (Test-Path $defaultApkPath)) {
  throw "Expected APK not found: $defaultApkPath"
}

Copy-Item -Path $defaultApkPath -Destination $variantApkPath -Force

Write-Host "Build complete."
Write-Host "Default APK: $defaultApkPath"
Write-Host "Variant APK: $variantApkPath"
