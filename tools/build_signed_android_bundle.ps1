#requires -Version 5.1

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$KeystorePath = (Join-Path $env:USERPROFILE "Documents\QtO-Secrets\qto-upload.jks"),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$KeyAlias = "qto-upload"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$flutterExecutable = Join-Path $projectRoot "tools\flutter\bin\flutter.bat"

if (-not (Test-Path -LiteralPath $KeystorePath -PathType Leaf)) {
    throw "QtO upload keystore not found: $KeystorePath"
}

if (-not (Test-Path -LiteralPath $flutterExecutable -PathType Leaf)) {
    throw "Bundled Flutter executable not found: $flutterExecutable"
}

$resolvedKeystorePath = (Resolve-Path -LiteralPath $KeystorePath).Path
$temporaryVariableNames = @(
    "MINDFLOW_RELEASE_STORE_FILE",
    "MINDFLOW_RELEASE_STORE_PASSWORD",
    "MINDFLOW_RELEASE_KEY_ALIAS",
    "MINDFLOW_RELEASE_KEY_PASSWORD",
    "GRADLE_OPTS"
)
$previousEnvironmentValues = @{}

foreach ($variableName in $temporaryVariableNames) {
    $previousEnvironmentValues[$variableName] =
        [Environment]::GetEnvironmentVariable($variableName, "Process")
}

function Read-QtOSecret {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Prompt
    )

    $secureValue = Read-Host $Prompt -AsSecureString
    $secretPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR(
        $secureValue
    )

    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR(
            $secretPointer
        )
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($secretPointer)
    }
}

$storePassword = $null
$keyPassword = $null

try {
    Write-Host "QtO signed Android App Bundle build"
    Write-Host "Keystore: $resolvedKeystorePath"
    Write-Host "Alias: $KeyAlias"
    Write-Host "Passwords stay in this PowerShell process and are not saved."

    $storePassword = Read-QtOSecret "Enter keystore password"
    $keyPassword = Read-QtOSecret "Enter key password"

    [Environment]::SetEnvironmentVariable(
        "MINDFLOW_RELEASE_STORE_FILE",
        $resolvedKeystorePath,
        "Process"
    )
    [Environment]::SetEnvironmentVariable(
        "MINDFLOW_RELEASE_STORE_PASSWORD",
        $storePassword,
        "Process"
    )
    [Environment]::SetEnvironmentVariable(
        "MINDFLOW_RELEASE_KEY_ALIAS",
        $KeyAlias,
        "Process"
    )
    [Environment]::SetEnvironmentVariable(
        "MINDFLOW_RELEASE_KEY_PASSWORD",
        $keyPassword,
        "Process"
    )
    $gradleOptions = $previousEnvironmentValues["GRADLE_OPTS"]
    if ([string]::IsNullOrWhiteSpace($gradleOptions)) {
        $gradleOptions = "-Dorg.gradle.daemon=false"
    }
    else {
        $gradleOptions = "$gradleOptions -Dorg.gradle.daemon=false"
    }
    [Environment]::SetEnvironmentVariable(
        "GRADLE_OPTS",
        $gradleOptions,
        "Process"
    )

    Push-Location $projectRoot
    try {
        & $flutterExecutable build appbundle --release
        $buildExitCode = $LASTEXITCODE
    }
    finally {
        Pop-Location
    }

    if ($buildExitCode -ne 0) {
        throw "QtO signed AAB build failed with exit code $buildExitCode."
    }

    $bundleDirectory = Join-Path $projectRoot "build\app\outputs\bundle\release"
    $bundleCandidates = @(
        Get-ChildItem -LiteralPath $bundleDirectory -Filter "*.aab" -File
    )

    if ($bundleCandidates.Count -ne 1) {
        throw "Expected exactly one release AAB in $bundleDirectory; found $($bundleCandidates.Count)."
    }

    $bundle = $bundleCandidates[0]
    $bundleHash = (Get-FileHash -LiteralPath $bundle.FullName -Algorithm SHA256).Hash.ToLowerInvariant()

    Write-Host ""
    Write-Host "SIGNED_AAB_BUILD_OK"
    Write-Host "Path: $($bundle.FullName)"
    Write-Host "Size: $($bundle.Length) bytes"
    Write-Host "SHA-256: $bundleHash"
}
finally {
    foreach ($variableName in $temporaryVariableNames) {
        [Environment]::SetEnvironmentVariable(
            $variableName,
            $previousEnvironmentValues[$variableName],
            "Process"
        )
    }

    $storePassword = $null
    $keyPassword = $null
}
