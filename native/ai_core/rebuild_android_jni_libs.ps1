param(
    [string[]]$Abi = @("arm64-v8a", "x86_64"),
    [switch]$Incremental,
    [switch]$EnableLiteRtLm,
    [switch]$DisableHexagon,
    [string]$LiteRtLmRoot = ""
)

$ErrorActionPreference = "Stop"
$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Resolve-Path (Join-Path $ScriptRoot "..\..")
$ContractPath = Join-Path $ScriptRoot "runtime_contract.json"
$ManifestPath = Join-Path $ProjectRoot "android\app\src\main\jniLibs\native_runtime_manifest.json"

function Get-NativeRuntimeContract {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ContractPath
    )

    if (-not (Test-Path $ContractPath)) {
        throw "Native runtime contract file was not found: $ContractPath"
    }

    $decoded = Get-Content $ContractPath -Raw | ConvertFrom-Json
    if ([string]::IsNullOrWhiteSpace($decoded.nativeBuildStamp) -or
        [string]::IsNullOrWhiteSpace($decoded.runtimeCompatibilityVersion)) {
        throw "Native runtime contract file is missing required fields: $ContractPath"
    }
    return $decoded
}

function Get-LibraryManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DirectoryPath
    )

    $libraries = foreach ($file in Get-ChildItem -Path $DirectoryPath -File -Filter "*.so" | Sort-Object Name) {
        [pscustomobject]@{
            name = $file.Name
            size = $file.Length
            sha256 = (Get-FileHash -Algorithm SHA256 -Path $file.FullName).Hash.ToLowerInvariant()
        }
    }

    return @($libraries)
}

function Get-ExistingNativeRuntimeManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ManifestPath
    )

    if (-not (Test-Path $ManifestPath)) {
        return $null
    }

    try {
        return Get-Content $ManifestPath -Raw | ConvertFrom-Json
    } catch {
        Write-Host "Warning: failed to parse existing native runtime manifest; rebuilding it from current jniLibs directories."
        return $null
    }
}

$contract = Get-NativeRuntimeContract -ContractPath $ContractPath

Write-Host "Rebuilding packaged Android native libraries from one runtime contract source..."
Write-Host "Native build stamp: $($contract.nativeBuildStamp)"
Write-Host "Runtime compatibility version: $($contract.runtimeCompatibilityVersion)"

foreach ($abiName in $Abi) {
    $enableLiteRtLmForAbi = $EnableLiteRtLm.IsPresent -and $abiName -eq "arm64-v8a"
    $args = @(
        "-ExecutionPolicy", "Bypass",
        "-File", (Join-Path $ScriptRoot "build_native.ps1"),
        "-ABI", $abiName,
        "-NativeBuildStamp", $contract.nativeBuildStamp,
        "-RuntimeCompatibilityVersion", $contract.runtimeCompatibilityVersion
    )
    if ($Incremental) {
        $args += "-Incremental"
    }
    if ($enableLiteRtLmForAbi) {
        $args += "-EnableLiteRtLm"
        if (-not [string]::IsNullOrWhiteSpace($LiteRtLmRoot)) {
            $args += @("-LiteRtLmRoot", $LiteRtLmRoot)
        }
    }
    if ($DisableHexagon) {
        $args += "-DisableHexagon"
    }

    Write-Host ""
    Write-Host "=== Building $abiName ==="
    & powershell @args
    if ($LASTEXITCODE -ne 0) {
        throw "Native build failed for ABI $abiName"
    }
}

$existingManifest = Get-ExistingNativeRuntimeManifest -ManifestPath $ManifestPath
$jniLibsRoot = Join-Path $ProjectRoot "android\app\src\main\jniLibs"
$allAbiNames = Get-ChildItem -Path $jniLibsRoot -Directory |
    Where-Object { Test-Path (Join-Path $_.FullName "*.so") } |
    Sort-Object Name |
    Select-Object -ExpandProperty Name

$abiEntries = [ordered]@{}
foreach ($abiName in $allAbiNames) {
    $jniLibsDir = Join-Path $ProjectRoot "android\app\src\main\jniLibs\$abiName"
    $existingAbiEntry = $null
    if ($null -ne $existingManifest -and $null -ne $existingManifest.abis) {
        $existingAbiEntry = $existingManifest.abis.PSObject.Properties[$abiName].Value
    }
    $litertLmEnabled = if ($Abi -contains $abiName) {
        $EnableLiteRtLm.IsPresent -and $abiName -eq "arm64-v8a"
    } elseif ($null -ne $existingAbiEntry) {
        [bool]$existingAbiEntry.litertLmEnabled
    } else {
        Test-Path (Join-Path $jniLibsDir "liblitert_lm_c_api.so")
    }
    $abiEntries[$abiName] = @{
        libraries = Get-LibraryManifest -DirectoryPath $jniLibsDir
        litertLmEnabled = $litertLmEnabled
    }
}

$manifest = [ordered]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    nativeBuildStamp = $contract.nativeBuildStamp
    runtimeCompatibilityVersion = $contract.runtimeCompatibilityVersion
    abis = $abiEntries
}

$manifest | ConvertTo-Json -Depth 6 | Set-Content -Path $ManifestPath -Encoding UTF8
Write-Host ""
Write-Host "Wrote native runtime manifest to $ManifestPath"
