param(
    [string]$SourceDir = "C:\tmp\litert-lm-v0.11.0",
    [string]$ModelPath = "C:\modelsForProject\gemma-4-E2B-it.litertlm",
    [switch]$SkipClone,
    [switch]$SkipDemoRun,
    [switch]$BuildCApiBundle
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$LiteRtRepoUrl = "https://github.com/google-ai-edge/LiteRT-LM.git"
$LiteRtTag = "v0.11.0"
$FixedPrompt = "Reply with the word WINDOWS_OK."
$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$NativeRoot = Resolve-Path (Join-Path $ScriptRoot "..")
$ProjectRoot = Resolve-Path (Join-Path $NativeRoot "..\..")
$EvidenceRoot = Join-Path $ProjectRoot "tmp\windows-ai-lab\upstream-proof"
$BundleRoot = Join-Path $NativeRoot "_windows-litert-bundle\x64"
$VerifyScriptPath = Join-Path $ScriptRoot "verify_litert_windows_bundle.ps1"
$BazelOutputBase = "C:\bzl"
$ShortTempRoot = "C:\t"

function Resolve-AbsolutePath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [switch]$AllowMissing
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw "Path must not be empty."
    }

    $expanded = [Environment]::ExpandEnvironmentVariables($Path)
    $candidate = if ([System.IO.Path]::IsPathRooted($expanded)) {
        $expanded
    } else {
        Join-Path (Get-Location) $expanded
    }

    $fullPath = [System.IO.Path]::GetFullPath($candidate)
    if (-not $AllowMissing -and -not (Test-Path $fullPath)) {
        throw "Path was not found: $fullPath"
    }
    return $fullPath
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

function Get-RequiredCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    $command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($null -eq $command) {
        throw "Required tool was not found on PATH: $Name"
    }
    return $command.Source
}

function Resolve-DumpbinPath {
    $candidates = @(
        "C:\Program Files\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe",
        "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe",
        "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe",
        "C:\Program Files (x86)\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe"
    )

    $resolved = foreach ($pattern in $candidates) {
        Get-ChildItem -Path $pattern -ErrorAction SilentlyContinue
    }

    $selected = $resolved |
        Sort-Object FullName -Descending |
        Select-Object -First 1

    if ($null -eq $selected) {
        throw "dumpbin.exe was not found. Install Visual Studio Build Tools 2022 with Desktop development with C++."
    }

    return $selected.FullName
}

function Get-PythonVersionInfo {
    param(
        [Parameter(Mandatory = $true)]
        [string]$PythonPath
    )

    $raw = & $PythonPath --version 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "python --version failed."
    }

    $joined = ($raw | Out-String).Trim()
    if ($joined -notmatch '^Python\s+(\d+)\.(\d+)\.(\d+)') {
        throw "Unable to parse Python version from '$joined'."
    }

    return [pscustomobject]@{
        Raw = $joined
        Major = [int]$Matches[1]
        Minor = [int]$Matches[2]
        Patch = [int]$Matches[3]
    }
}

function Assert-Python313 {
    param(
        [Parameter(Mandatory = $true)]
        [pscustomobject]$VersionInfo
    )

    if ($VersionInfo.Major -ne 3 -or $VersionInfo.Minor -ne 13) {
        throw "Python 3.13.x is required. Detected: $($VersionInfo.Raw)"
    }
}

function Assert-GitLongPaths {
    $value = (& git config --global core.longpaths 2>$null | Out-String).Trim()
    if ($value -ne "true") {
        throw "git config --global core.longpaths must be true. Detected: '$value'"
    }
}

function Assert-WindowsLongPaths {
    $enabled = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem').LongPathsEnabled
    if ([int]$enabled -ne 1) {
        throw "Windows LongPathsEnabled must be 1. Detected: $enabled"
    }
}

function Invoke-CapturedProcess {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,
        [string]$WorkingDirectory = (Get-Location).Path
    )

    $stdoutPath = [System.IO.Path]::GetTempFileName()
    $stderrPath = [System.IO.Path]::GetTempFileName()

    try {
        $process = Start-Process `
            -FilePath $FilePath `
            -ArgumentList $Arguments `
            -WorkingDirectory $WorkingDirectory `
            -NoNewWindow `
            -Wait `
            -PassThru `
            -RedirectStandardOutput $stdoutPath `
            -RedirectStandardError $stderrPath

        $stdout = if (Test-Path $stdoutPath) {
            Get-Content -LiteralPath $stdoutPath -Raw
        } else {
            ""
        }
        $stderr = if (Test-Path $stderrPath) {
            Get-Content -LiteralPath $stderrPath -Raw
        } else {
            ""
        }

        return [pscustomobject]@{
            FilePath = $FilePath
            Arguments = @($Arguments)
            WorkingDirectory = $WorkingDirectory
            ExitCode = $process.ExitCode
            StdOut = $stdout
            StdErr = $stderr
        }
    }
    finally {
        Remove-Item -LiteralPath $stdoutPath -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $stderrPath -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-CheckedProcess {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,
        [string]$WorkingDirectory = (Get-Location).Path,
        [Parameter(Mandatory = $true)]
        [string]$FailureMessage
    )

    $result = Invoke-CapturedProcess -FilePath $FilePath -Arguments $Arguments -WorkingDirectory $WorkingDirectory
    if ($result.ExitCode -ne 0) {
        throw "$FailureMessage`nSTDOUT:`n$($result.StdOut)`nSTDERR:`n$($result.StdErr)"
    }
    return $result
}

function Write-Utf8Json {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [object]$Value
    )

    $Value |
        ConvertTo-Json -Depth 12 |
        Set-Content -Path $Path -Encoding utf8
}

function Get-TrimmedText {
    param(
        [AllowNull()]
        [string]$Text,
        [int]$MaxChars = 16000
    )

    if ([string]::IsNullOrEmpty($Text)) {
        return ""
    }

    if ($Text.Length -le $MaxChars) {
        return $Text
    }

    $headLength = [Math]::Floor($MaxChars / 2)
    $tailLength = $MaxChars - $headLength
    return $Text.Substring(0, $headLength) +
        "`n...<truncated>...`n" +
        $Text.Substring($Text.Length - $tailLength, $tailLength)
}

function Ensure-LiteRtSource {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ResolvedSourceDir
    )

    if (-not (Test-Path $ResolvedSourceDir)) {
        if ($SkipClone) {
            throw "Source directory does not exist and -SkipClone was set: $ResolvedSourceDir"
        }

        $parentDir = Split-Path -Parent $ResolvedSourceDir
        Ensure-Directory -Path $parentDir
        [void](Invoke-CheckedProcess `
            -FilePath "git" `
            -Arguments @("clone", "--branch", $LiteRtTag, "--depth", "1", $LiteRtRepoUrl, $ResolvedSourceDir) `
            -FailureMessage "LiteRT-LM clone failed.")
    } elseif (-not (Test-Path (Join-Path $ResolvedSourceDir ".git"))) {
        throw "Source directory exists but is not a git checkout: $ResolvedSourceDir"
    }

    [void](Invoke-CheckedProcess `
        -FilePath "git" `
        -Arguments @("-C", $ResolvedSourceDir, "lfs", "install") `
        -FailureMessage "git lfs install failed inside LiteRT-LM checkout.")
    [void](Invoke-CheckedProcess `
        -FilePath "git" `
        -Arguments @("-C", $ResolvedSourceDir, "lfs", "pull") `
        -FailureMessage "git lfs pull failed inside LiteRT-LM checkout.")

    $headCommit = (& git -C $ResolvedSourceDir rev-parse HEAD | Out-String).Trim()
    $tagCommit = (& git -C $ResolvedSourceDir rev-list -n 1 $LiteRtTag | Out-String).Trim()
    if ([string]::IsNullOrWhiteSpace($headCommit) -or [string]::IsNullOrWhiteSpace($tagCommit)) {
        throw "Unable to resolve LiteRT-LM source commit for $LiteRtTag."
    }
    if ($headCommit -ne $tagCommit) {
        throw "LiteRT-LM checkout HEAD '$headCommit' does not match tag $LiteRtTag commit '$tagCommit'."
    }

    return [pscustomobject]@{
        HeadCommit = $headCommit
        TagCommit = $tagCommit
    }
}

function Get-BazelArgs {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,
        [Parameter(Mandatory = $true)]
        [string]$ResolvedSourceDir
    )

    return $Arguments
}

function Get-BazelStartupArgs {
    Ensure-Directory -Path $BazelOutputBase
    return "--output_base=$BazelOutputBase"
}

function Set-ShortTempEnvironment {
    Ensure-Directory -Path $ShortTempRoot
    $env:TEMP = $ShortTempRoot
    $env:TMP = $ShortTempRoot
}

function Find-OutputFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Root,
        [Parameter(Mandatory = $true)]
        [string]$Filter
    )

    $match = Get-ChildItem -Path $Root -Recurse -File -Filter $Filter -ErrorAction SilentlyContinue |
        Sort-Object FullName |
        Select-Object -First 1

    if ($null -eq $match) {
        throw "Expected output file was not found: $Filter under $Root"
    }

    return $match.FullName
}

function New-WindowsCApiOverlay {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ResolvedSourceDir
    )

    $overlayDir = Join-Path $ResolvedSourceDir "mindflow"
    Ensure-Directory -Path $overlayDir
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)

    $anchorSource = @'
#include "c/engine.h"

extern "C" __declspec(dllexport) int mindflow_litert_lm_c_api_anchor() {
  LiteRtLmSessionConfig* config = litert_lm_session_config_create();
  if (config == nullptr) {
    return 1;
  }
  litert_lm_session_config_delete(config);
  return 0;
}
'@
    [System.IO.File]::WriteAllText(
        (Join-Path $overlayDir "windows_c_api_anchor.cc"),
        $anchorSource,
        $utf8NoBom
    )

    $buildFile = @'
cc_binary(
    name = "litert_lm_c_api",
    srcs = ["windows_c_api_anchor.cc"],
    linkshared = True,
    deps = ["//c:engine_cpu"],
)
'@
    [System.IO.File]::WriteAllText(
        (Join-Path $overlayDir "BUILD"),
        $buildFile,
        $utf8NoBom
    )
}

function Test-IsSystemDllName {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    $upper = $Name.ToUpperInvariant()
    if ($upper -like "API-MS-WIN-*" -or $upper -like "EXT-MS-WIN-*") {
        return $true
    }

    return @(
        "ADVAPI32.DLL",
        "BCRYPT.DLL",
        "BCRYPTPRIMITIVES.DLL",
        "COMBASE.DLL",
        "DBGHELP.DLL",
        "GDI32.DLL",
        "KERNEL32.DLL",
        "MSVCP140.DLL",
        "NTDLL.DLL",
        "OLE32.DLL",
        "RPCRT4.DLL",
        "SHELL32.DLL",
        "UCRTBASE.DLL",
        "USER32.DLL",
        "VCRUNTIME140.DLL",
        "VCRUNTIME140_1.DLL",
        "VCRUNTIME140_THREADS.DLL",
        "WS2_32.DLL"
    ) -contains $upper
}

function Get-DependentDllNames {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DumpbinPath,
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    $output = & $DumpbinPath /dependents $LibraryPath
    if ($LASTEXITCODE -ne 0) {
        throw "dumpbin /dependents failed for $LibraryPath"
    }

    $names = foreach ($line in $output) {
        $trimmed = $line.Trim()
        if ($trimmed -match '^[A-Za-z0-9_.-]+\.dll$') {
            $trimmed
        }
    }

    return @($names | Sort-Object -Unique)
}

function Resolve-DependencyPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SearchRoot,
        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    $match = Get-ChildItem -Path $SearchRoot -Recurse -File -Filter $Name -ErrorAction SilentlyContinue |
        Sort-Object FullName |
        Select-Object -First 1

    if ($null -eq $match) {
        throw "Unable to resolve dependent DLL '$Name' under $SearchRoot"
    }

    return $match.FullName
}

function Copy-WindowsCApiBundle {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ResolvedSourceDir
    )

    New-WindowsCApiOverlay -ResolvedSourceDir $ResolvedSourceDir
    $dumpbinPath = Resolve-DumpbinPath
    $bazelStartupArgs = @(Get-BazelStartupArgs)
    $bazelArgs = @(Get-BazelArgs `
        -ResolvedSourceDir $ResolvedSourceDir `
        -Arguments @("build", "//mindflow:litert_lm_c_api", "--config=windows", "-c", "opt"))
    [void](Invoke-CheckedProcess `
        -FilePath "bazelisk" `
        -Arguments @($bazelStartupArgs + $bazelArgs) `
        -WorkingDirectory $ResolvedSourceDir `
        -FailureMessage "LiteRT-LM Windows C API bundle build failed.")

    $bazelBinDir = Join-Path $ResolvedSourceDir "bazel-bin"
    $cApiDllPath = Find-OutputFile -Root $bazelBinDir -Filter "litert_lm_c_api.dll"
    $prebuiltWindowsDir = Join-Path $ResolvedSourceDir "prebuilt\\windows_x86_64"

    Ensure-Directory -Path $BundleRoot
    Copy-Item -LiteralPath $cApiDllPath -Destination (Join-Path $BundleRoot "litert_lm_c_api.dll") -Force

    if (-not (Test-Path $prebuiltWindowsDir)) {
        throw "Expected Windows prebuilt runtime directory was not found: $prebuiltWindowsDir"
    }
    Get-ChildItem -LiteralPath $prebuiltWindowsDir -File -Filter "*.dll" | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $BundleRoot $_.Name) -Force
    }

    foreach ($dependencyName in Get-DependentDllNames -DumpbinPath $dumpbinPath -LibraryPath $cApiDllPath) {
        if (Test-IsSystemDllName -Name $dependencyName) {
            continue
        }
        $dependencyPath = Resolve-DependencyPath -SearchRoot $bazelBinDir -Name $dependencyName
        Copy-Item -LiteralPath $dependencyPath -Destination (Join-Path $BundleRoot $dependencyName) -Force
    }
}

$ResolvedSourceDir = Resolve-AbsolutePath -Path $SourceDir -AllowMissing
$ResolvedModelPath = Resolve-AbsolutePath -Path $ModelPath
$projectRootPrefix = $ProjectRoot.Path.TrimEnd('\') + '\'
if ($ResolvedSourceDir.StartsWith($projectRootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "SourceDir must stay outside the repository to avoid a nested git checkout. Use a path under C:\tmp or another external directory."
}
$modelItem = Get-Item -LiteralPath $ResolvedModelPath
if ($modelItem.PSIsContainer) {
    throw "Model path must point to a regular file: $ResolvedModelPath"
}
if ([System.IO.Path]::GetExtension($ResolvedModelPath).ToLowerInvariant() -ne ".litertlm") {
    throw "Model path must end with .litertlm: $ResolvedModelPath"
}

$gitPath = Get-RequiredCommand -Name "git"
$gitLfsPath = Get-RequiredCommand -Name "git-lfs"
$bashPath = Get-RequiredCommand -Name "bash"
$bazeliskPath = Get-RequiredCommand -Name "bazelisk"
$pythonPath = Get-RequiredCommand -Name "python"
$javaPath = Get-RequiredCommand -Name "java"
if ([string]::IsNullOrWhiteSpace($env:JAVA_HOME)) {
    throw "JAVA_HOME is required."
}

$pythonVersion = Get-PythonVersionInfo -PythonPath $pythonPath
Assert-Python313 -VersionInfo $pythonVersion
Assert-GitLongPaths
Assert-WindowsLongPaths
Set-ShortTempEnvironment

$sourceState = Ensure-LiteRtSource -ResolvedSourceDir $ResolvedSourceDir
Ensure-Directory -Path $EvidenceRoot

$modelHash = Get-FileHash -LiteralPath $ResolvedModelPath -Algorithm SHA256
$upstreamBuildStartupArgs = @(Get-BazelStartupArgs)
$upstreamBuildArgs = @(Get-BazelArgs `
    -ResolvedSourceDir $ResolvedSourceDir `
    -Arguments @("build", "//runtime/engine:litert_lm_main", "--config=windows", "--verbose_failures"))
$buildResult = Invoke-CheckedProcess `
    -FilePath $bazeliskPath `
    -Arguments @($upstreamBuildStartupArgs + $upstreamBuildArgs) `
    -WorkingDirectory $ResolvedSourceDir `
    -FailureMessage "LiteRT-LM Windows demo build failed."

$demoPath = Join-Path $ResolvedSourceDir "bazel-bin\runtime\engine\litert_lm_main.exe"
if (-not (Test-Path $demoPath)) {
    $demoPath = Find-OutputFile -Root (Join-Path $ResolvedSourceDir "bazel-bin") -Filter "litert_lm_main.exe"
}

$runs = @()
if (-not $SkipDemoRun) {
    $demoArgs = @(
        "--backend=cpu",
        "--model_path=$ResolvedModelPath",
        "--input_prompt=$FixedPrompt"
    )

    foreach ($runIndex in 1..2) {
        $runResult = Invoke-CapturedProcess `
            -FilePath $demoPath `
            -Arguments $demoArgs `
            -WorkingDirectory $ResolvedSourceDir

        if ($runResult.ExitCode -ne 0) {
            throw "LiteRT-LM Windows CPU proof run $runIndex failed.`nSTDOUT:`n$($runResult.StdOut)`nSTDERR:`n$($runResult.StdErr)"
        }
        if ([string]::IsNullOrWhiteSpace($runResult.StdOut.Trim())) {
            throw "LiteRT-LM Windows CPU proof run $runIndex returned no non-whitespace stdout."
        }

        $runRecord = [pscustomobject]@{
            runIndex = $runIndex
            exitCode = $runResult.ExitCode
            stdout = $runResult.StdOut
            stderr = $runResult.StdErr
            command = @{
                filePath = $runResult.FilePath
                arguments = @($runResult.Arguments)
                workingDirectory = $runResult.WorkingDirectory
            }
        }
        $runs += $runRecord
        Write-Utf8Json -Path (Join-Path $EvidenceRoot ("cpu-run-$runIndex.json")) -Value $runRecord
    }
}

if ($BuildCApiBundle) {
    Copy-WindowsCApiBundle -ResolvedSourceDir $ResolvedSourceDir
    & $VerifyScriptPath -BundleDir $BundleRoot
    if ($LASTEXITCODE -ne 0) {
        throw "LiteRT-LM Windows bundle verification failed."
    }
}

$summary = [pscustomobject]@{
    generatedAtUtc = [DateTime]::UtcNow.ToString("o")
    source = @{
        repositoryUrl = $LiteRtRepoUrl
        tag = $LiteRtTag
        sourceDir = $ResolvedSourceDir
        headCommit = $sourceState.HeadCommit
        tagCommit = $sourceState.TagCommit
    }
    model = @{
        path = $ResolvedModelPath
        fileName = $modelItem.Name
        bytes = $modelItem.Length
        sha256 = $modelHash.Hash.ToLowerInvariant()
    }
    prerequisites = @{
        git = $gitPath
        gitLfs = $gitLfsPath
        bash = $bashPath
        bazelisk = $bazeliskPath
        python = @{
            path = $pythonPath
            version = $pythonVersion.Raw
        }
        java = $javaPath
        javaHome = $env:JAVA_HOME
        temp = $env:TEMP
        tmp = $env:TMP
        bazelOutputBase = $BazelOutputBase
        windowsLongPathsEnabled = 1
        gitLongPaths = "true"
    }
    build = @{
        filePath = $bazeliskPath
        startupArguments = @($upstreamBuildStartupArgs)
        arguments = @($upstreamBuildArgs)
        workingDirectory = $ResolvedSourceDir
        exitCode = $buildResult.ExitCode
        stdout = Get-TrimmedText -Text $buildResult.StdOut
        stderr = Get-TrimmedText -Text $buildResult.StdErr
    }
    prompt = $FixedPrompt
    runs = @($runs)
    bundle = if ($BuildCApiBundle) {
        @{
            directory = $BundleRoot
        }
    } else {
        $null
    }
}

Write-Utf8Json -Path (Join-Path $EvidenceRoot "summary.json") -Value $summary
Write-Host "Windows LiteRT-LM upstream proof completed."
