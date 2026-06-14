param(
    [ValidateSet("Debug", "Release")]
    [string]$Configuration = "Release",
    [switch]$EnableLiteRtLm,
    [switch]$StageForFlutter,
    [switch]$SkipSmokeTests,
    [string]$LiteRtBundleDir = ""
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Resolve-Path (Join-Path $ScriptRoot "..\..")
$BuildDir = Join-Path $ScriptRoot ("build-windows-" + $Configuration.ToLowerInvariant())
$RuntimeStageDir = Join-Path $BuildDir "runtime\x64"
$FlutterRuntimeDir = Join-Path $ProjectRoot "windows\ai_runtime\x64"
$VerifyScriptPath = Join-Path $ScriptRoot "scripts\verify_litert_windows_bundle.ps1"

$RequiredRuntimeFiles = @(
    "mindflow_ai.dll",
    "llama.dll",
    "ggml.dll",
    "ggml-base.dll",
    "ggml-cpu.dll"
)

function Resolve-ExistingPath {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Candidates,
        [Parameter(Mandatory = $true)]
        [string]$MissingMessage
    )

    foreach ($candidate in $Candidates) {
        if (Test-Path $candidate) {
            return $candidate
        }
    }

    throw $MissingMessage
}

function Ensure-Directory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    if (-not (Test-Path $Path)) {
        [void](New-Item -ItemType Directory -Path $Path -Force)
    }
}

function Assert-PathWithinRoot {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath,
        [Parameter(Mandatory = $true)]
        [string]$CandidatePath
    )

    $resolvedRoot = [System.IO.Path]::GetFullPath($RootPath).TrimEnd('\') + '\'
    $resolvedCandidate = [System.IO.Path]::GetFullPath($CandidatePath)
    if (-not $resolvedCandidate.StartsWith($resolvedRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing to operate outside the expected root. Root=$resolvedRoot Candidate=$resolvedCandidate"
    }
}

function Reset-DirectoryContents {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DirectoryPath,
        [Parameter(Mandatory = $true)]
        [string]$ExpectedRoot
    )

    Ensure-Directory -Path $DirectoryPath
    Assert-PathWithinRoot -RootPath $ExpectedRoot -CandidatePath $DirectoryPath

    Get-ChildItem -LiteralPath $DirectoryPath -Force -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force
    }
}

function Import-CmdEnvironment {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BatchFile
    )

    $envLines = & cmd.exe /s /c "`"$BatchFile`" >nul && set"
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to import environment from $BatchFile"
    }

    foreach ($line in $envLines) {
        $separator = $line.IndexOf("=")
        if ($separator -le 0) {
            continue
        }
        $name = $line.Substring(0, $separator)
        $value = $line.Substring($separator + 1)
        Set-Item -Path ("Env:" + $name) -Value $value
    }
}

function Copy-RequiredRuntimeFiles {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BuildDirPath,
        [Parameter(Mandatory = $true)]
        [string]$StageDirPath
    )

    $dependencyDir = Join-Path $BuildDirPath "bin"
    foreach ($fileName in $RequiredRuntimeFiles) {
        $sourcePath = if ($fileName -eq "mindflow_ai.dll") {
            Join-Path $BuildDirPath $fileName
        } else {
            Join-Path $dependencyDir $fileName
        }

        if (-not (Test-Path $sourcePath)) {
            throw "Required runtime file was not found: $sourcePath"
        }

        Copy-Item -LiteralPath $sourcePath -Destination (Join-Path $StageDirPath $fileName) -Force
    }
}

function Copy-LiteRtBundleIfPresent {
    param(
        [Parameter(Mandatory = $true)]
        [string]$StageDirPath,
        [string]$RequestedBundleDir
    )

    $candidateDir = if (-not [string]::IsNullOrWhiteSpace($RequestedBundleDir)) {
        $RequestedBundleDir
    } else {
        Join-Path $ScriptRoot "_windows-litert-bundle\x64"
    }

    if (-not (Test-Path $candidateDir)) {
        return $null
    }

    $resolvedBundleDir = [System.IO.Path]::GetFullPath($candidateDir)
    Get-ChildItem -LiteralPath $resolvedBundleDir -File -Filter "*.dll" | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $StageDirPath $_.Name) -Force
    }
    foreach ($extraName in @("manifest.json", "runtime-files.txt")) {
        $extraPath = Join-Path $resolvedBundleDir $extraName
        if (Test-Path $extraPath) {
            Copy-Item -LiteralPath $extraPath -Destination (Join-Path $StageDirPath $extraName) -Force
        }
    }

    return $resolvedBundleDir
}

function Invoke-NativeSmokeTests {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BuildDirPath,
        [Parameter(Mandatory = $true)]
        [string]$StageDirPath
    )

    $hostSmokeExe = Join-Path $BuildDirPath "mindflow_ai_native_smoke_test.exe"
    $abiSmokeExe = Join-Path $BuildDirPath "windows_abi_smoke_test.exe"
    foreach ($exePath in @($hostSmokeExe, $abiSmokeExe)) {
        if (-not (Test-Path $exePath)) {
            throw "Required smoke executable was not found: $exePath"
        }
    }

    $previousPath = $env:PATH
    try {
        $env:PATH = $StageDirPath + ";" + $previousPath

        & $hostSmokeExe
        if ($LASTEXITCODE -ne 0) {
            throw "mindflow_ai_native_smoke_test.exe failed with exit code $LASTEXITCODE"
        }

        & $abiSmokeExe $StageDirPath
        if ($LASTEXITCODE -ne 0) {
            throw "windows_abi_smoke_test.exe failed with exit code $LASTEXITCODE"
        }
    }
    finally {
        $env:PATH = $previousPath
    }
}

$vsDevCmdPath = Resolve-ExistingPath `
    -Candidates @(
        "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat",
        "C:\Program Files\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
    ) `
    -MissingMessage "vcvars64.bat was not found. Install Visual Studio Build Tools 2022 with Desktop development with C++."

$cmakePath = Resolve-ExistingPath `
    -Candidates @(
        "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe",
        "C:\Users\Ali\AppData\Local\Android\Sdk\cmake\4.1.2\bin\cmake.exe"
    ) `
    -MissingMessage "cmake.exe was not found in the expected Visual Studio or Android SDK locations."

Import-CmdEnvironment -BatchFile $vsDevCmdPath

$cmakeArgs = @(
    "-G", "Ninja",
    "-S", $ScriptRoot,
    "-B", $BuildDir,
    "-DCMAKE_BUILD_TYPE=$Configuration",
    "-DMINDFLOW_ENABLE_LITERT_LM=$($EnableLiteRtLm.IsPresent.ToString().ToUpperInvariant())"
)

& $cmakePath @cmakeArgs
if ($LASTEXITCODE -ne 0) {
    throw "CMake configure failed."
}

$buildTargets = @(
    "mindflow_ai",
    "mindflow_ai_native_smoke_test",
    "windows_abi_smoke_test"
)
if ($EnableLiteRtLm) {
    $buildTargets += "mindflow_ai_windows_prompt_runner"
}

& $cmakePath --build $BuildDir --target @buildTargets --parallel 4
if ($LASTEXITCODE -ne 0) {
    throw "CMake build failed."
}

Reset-DirectoryContents -DirectoryPath $RuntimeStageDir -ExpectedRoot $BuildDir
Copy-RequiredRuntimeFiles -BuildDirPath $BuildDir -StageDirPath $RuntimeStageDir
$resolvedLiteRtBundleDir = Copy-LiteRtBundleIfPresent -StageDirPath $RuntimeStageDir -RequestedBundleDir $LiteRtBundleDir

if (-not $SkipSmokeTests) {
    Invoke-NativeSmokeTests -BuildDirPath $BuildDir -StageDirPath $RuntimeStageDir
}

if ($resolvedLiteRtBundleDir -ne $null -and (Test-Path (Join-Path $RuntimeStageDir "litert_lm_c_api.dll"))) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $VerifyScriptPath -BundleDir $RuntimeStageDir -RequireMindflowRuntime
    if ($LASTEXITCODE -ne 0) {
        throw "Windows runtime bundle verification failed."
    }
}

if ($StageForFlutter) {
    Reset-DirectoryContents -DirectoryPath $FlutterRuntimeDir -ExpectedRoot (Join-Path $ProjectRoot "windows")
    Copy-Item -Path (Join-Path $RuntimeStageDir "*") -Destination $FlutterRuntimeDir -Recurse -Force
}

Write-Host "Windows native build completed."
Write-Host "Build directory: $BuildDir"
Write-Host "Runtime stage: $RuntimeStageDir"
if ($StageForFlutter) {
    Write-Host "Flutter runtime stage: $FlutterRuntimeDir"
}
