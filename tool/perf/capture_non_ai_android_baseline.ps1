param(
    [string]$Serial,
    [string]$PackageName = "com.mindflow.mind_flow",
    [string]$LaunchActivity = "com.mindflow.mind_flow/.SplashActivity",
    [string]$ArtifactRoot,
    [int]$TraceDurationSeconds = 20,
    [switch]$PrepareProfileBuild,
    [switch]$SkipPerfetto,
    [switch]$SkipGfxinfo,
    [switch]$SkipMeminfo
)

$ErrorActionPreference = "Stop"

function Invoke-Adb {
    param(
        [string[]]$Arguments,
        [switch]$AllowFailure
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $previousNativeErrorPreference = $PSNativeCommandUseErrorActionPreference
    $ErrorActionPreference = "Continue"
    $PSNativeCommandUseErrorActionPreference = $false
    try {
        $output = & adb @Arguments 2>&1
    } finally {
        $ErrorActionPreference = $previousErrorActionPreference
        $PSNativeCommandUseErrorActionPreference = $previousNativeErrorPreference
    }

    if (-not $AllowFailure -and $LASTEXITCODE -ne 0) {
        throw "adb $($Arguments -join ' ') failed.`n$output"
    }
    return $output
}

function Get-RepoRoot {
    $scriptPath = $PSCommandPath
    if (-not $scriptPath) {
        $scriptPath = $MyInvocation.MyCommand.Definition
    }
    if (-not $scriptPath) {
        throw "Unable to resolve the script path. Run this script from its file path, not from an interactive pasted block."
    }
    $scriptRoot = Split-Path -Parent $scriptPath
    return Split-Path -Parent (Split-Path -Parent $scriptRoot)
}

function Install-ProfileBuild {
    param(
        [string]$RepoRoot,
        [string]$Serial
    )

    Write-Host ""
    Write-Host "Preparing Flutter profile build..." -ForegroundColor Yellow
    Push-Location $RepoRoot
    try {
        & flutter build apk --profile
        if ($LASTEXITCODE -ne 0) {
            throw "flutter build apk --profile failed."
        }
    } finally {
        Pop-Location
    }

    $profileApkPath = Join-Path $RepoRoot "build\app\outputs\flutter-apk\app-profile.apk"
    if (-not (Test-Path $profileApkPath)) {
        throw "Profile APK was not found at $profileApkPath after the build completed."
    }

    Write-Host "Installing profile build on $Serial..." -ForegroundColor Yellow
    Invoke-Adb -Arguments @("-s", $Serial, "install", "-r", $profileApkPath) | Out-Null
}

function Ensure-DeviceAwakeAndUnlocked {
    param([string]$Serial)

    Invoke-Adb -Arguments @("-s", $Serial, "shell", "input", "keyevent", "KEYCODE_WAKEUP") -AllowFailure | Out-Null
    Invoke-Adb -Arguments @("-s", $Serial, "shell", "wm", "dismiss-keyguard") -AllowFailure | Out-Null
    Invoke-Adb -Arguments @("-s", $Serial, "shell", "input", "keyevent", "82") -AllowFailure | Out-Null
    Start-Sleep -Seconds 1

    $powerDump = Invoke-Adb -Arguments @("-s", $Serial, "shell", "dumpsys", "power")
    $policyDump = Invoke-Adb -Arguments @("-s", $Serial, "shell", "dumpsys", "window", "policy")
    $isAwake = ($powerDump | Select-String -Pattern "mWakefulness=Awake") -ne $null
    $isKeyguardShowing = ($policyDump | Select-String -Pattern "showing=true|mIsShowing=true") -ne $null

    if (-not $isAwake -or $isKeyguardShowing) {
        throw @"
The Android device is not fully awake and unlocked yet.
Unlock the device manually, keep the screen on, and rerun the script.
"@
    }
}

function Set-DeviceStayAwake {
    param(
        [string]$Serial,
        [bool]$Enabled
    )

    $value = if ($Enabled) { "true" } else { "false" }
    Invoke-Adb -Arguments @("-s", $Serial, "shell", "svc", "power", "stayon", $value) -AllowFailure | Out-Null
}

function Resolve-DeviceSerial {
    param([string]$PreferredSerial)

    if ($PreferredSerial) {
        Invoke-Adb -Arguments @("-s", $PreferredSerial, "get-state") | Out-Null
        return $PreferredSerial
    }

    $deviceLines = Invoke-Adb -Arguments @("devices")
    $serials = @()
    foreach ($line in $deviceLines) {
        if ($line -match "^(?<serial>\S+)\s+device$") {
            $serials += $Matches["serial"]
        }
    }

    if ($serials.Count -eq 0) {
        throw "No adb device is attached. Connect a phone/tablet or start an emulator, then rerun this script."
    }

    if ($serials.Count -gt 1) {
        throw "Multiple adb devices are attached. Re-run with -Serial and choose one of: $($serials -join ', ')"
    }

    return $serials[0]
}

function Wait-ForDeviceFileStable {
    param(
        [string]$Serial,
        [string]$DevicePath,
        [int]$TimeoutSeconds = 45
    )

    $lastSize = ""
    $stableCount = 0
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)

    while ((Get-Date) -lt $deadline) {
        $sizeLine = Invoke-Adb -Arguments @("-s", $Serial, "shell", "ls", "-l", $DevicePath) -AllowFailure
        if ($LASTEXITCODE -eq 0 -and $sizeLine) {
            $line = ($sizeLine | Select-Object -First 1).ToString().Trim()
            $tokens = $line -split "\s+"
            if ($tokens.Count -ge 5) {
                $size = $tokens[4]
                if ($size -eq $lastSize -and $size -ne "0") {
                    $stableCount += 1
                    if ($stableCount -ge 2) {
                        return
                    }
                } else {
                    $stableCount = 0
                }
                $lastSize = $size
            }
        }
        Start-Sleep -Seconds 1
    }

    throw "Timed out waiting for $DevicePath to become stable on the device."
}

function New-FlowSpec {
    param(
        [string]$Id,
        [string]$Title,
        [string]$Instruction
    )

    return [pscustomobject]@{
        Id = $Id
        Title = $Title
        Instruction = $Instruction
    }
}

$repoRoot = Get-RepoRoot
if (-not $ArtifactRoot) {
    $ArtifactRoot = Join-Path $repoRoot "artifacts\perf"
}

$resolvedSerial = Resolve-DeviceSerial -PreferredSerial $Serial
if ($PrepareProfileBuild) {
    Install-ProfileBuild -RepoRoot $repoRoot -Serial $resolvedSerial
}

$timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$runDir = Join-Path $ArtifactRoot $timestamp
New-Item -ItemType Directory -Path $runDir -Force | Out-Null

$flows = @(
    (New-FlowSpec -Id "01_cold_open_notes" -Title "Cold open to Notes" -Instruction "The script will force-stop and relaunch QtO. Wait until Notes is fully settled, then press Enter."),
    (New-FlowSpec -Id "02_switch_all_tabs" -Title "Switch across all five tabs" -Instruction "Starting on Notes, switch across Inbox, Tasks, Notes, Routine, and Stats once, then press Enter."),
    (New-FlowSpec -Id "03_scroll_notes" -Title "Scroll a populated Notes list/grid" -Instruction "Scroll Notes for several screens with normal speed in both directions, then press Enter."),
    (New-FlowSpec -Id "04_scroll_tasks" -Title "Scroll Tasks with expanded/collapsed cards" -Instruction "Expand and collapse task cards while scrolling the Tasks screen, then press Enter."),
    (New-FlowSpec -Id "05_editors" -Title "Open and close task/routine/note editors" -Instruction "Open each editor once and close it again without using AI actions, then press Enter."),
    (New-FlowSpec -Id "06_settings_dialogs" -Title "Open Settings, import/export, and archive dialogs" -Instruction "Open Settings plus the non-AI import/export/archive dialogs, then press Enter."),
    (New-FlowSpec -Id "07_long_press_menus" -Title "Open long-press menus and popup menus" -Instruction "Open the Notes, Tasks, and Routine long-press or popup menus once each, then press Enter.")
)

$deviceModel = (Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "getprop", "ro.product.model") | Select-Object -First 1).ToString().Trim()
$androidRelease = (Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "getprop", "ro.build.version.release") | Select-Object -First 1).ToString().Trim()
$flutterVersion = (& flutter --version 2>&1 | Select-Object -First 1)
$packageDump = Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "dumpsys", "package", $PackageName)
$profileFlags = $packageDump | Where-Object { $_ -match "DEBUGGABLE|profileable|isProfileable" }
if (-not $profileFlags) {
    $profileFlags = @("No explicit profileability lines were reported in dumpsys output.")
}

@(
    "# QtO Non-AI Android Performance Baseline"
    ""
    "- Run timestamp: $timestamp"
    "- adb serial: $resolvedSerial"
    "- Device model: $deviceModel"
    "- Android release: $androidRelease"
    "- Package: $PackageName"
    "- Flutter: $flutterVersion"
    "- Trace duration seconds: $TraceDurationSeconds"
    "- Perfetto enabled: $([bool](-not $SkipPerfetto))"
    "- gfxinfo enabled: $([bool](-not $SkipGfxinfo))"
    "- meminfo enabled: $([bool](-not $SkipMeminfo))"
    ""
    "## Package profile flags"
    ""
    ($profileFlags | ForEach-Object { "- $($_.Trim())" })
    ""
    "## Operator flow verdicts"
    ""
    ($flows | ForEach-Object { "- [ ] $($_.Title): TODO" })
) | Set-Content -Path (Join-Path $runDir "baseline-summary.md")

$packageDump | Set-Content -Path (Join-Path $runDir "package-dumpsys.txt")

Write-Host ""
Write-Host "QtO non-AI baseline capture" -ForegroundColor Yellow
Write-Host "Artifacts: $runDir"
Write-Host "Device: $resolvedSerial ($deviceModel / Android $androidRelease)"
Write-Host ""
Write-Host "If a profile build is not installed yet, rerun with:"
Write-Host "  .\\tool\\perf\\capture_non_ai_android_baseline.ps1 -Serial $resolvedSerial -PrepareProfileBuild"
Write-Host ""

Set-DeviceStayAwake -Serial $resolvedSerial -Enabled $true
try {
    foreach ($flow in $flows) {
        $flowDir = Join-Path $runDir $flow.Id
        New-Item -ItemType Directory -Path $flowDir -Force | Out-Null

        Write-Host ""
        Write-Host "=== $($flow.Title) ===" -ForegroundColor Cyan
        Write-Host $flow.Instruction

        Ensure-DeviceAwakeAndUnlocked -Serial $resolvedSerial

        if (-not $SkipGfxinfo) {
            Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "dumpsys", "gfxinfo", $PackageName, "reset") | Out-Null
        }

        $deviceTracePath = "/data/misc/perfetto-traces/$($flow.Id).pftrace"
        if (-not $SkipPerfetto) {
            Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "rm", "-f", $deviceTracePath) -AllowFailure | Out-Null
            Invoke-Adb -Arguments @(
                "-s", $resolvedSerial, "shell", "perfetto",
                "--background",
                "-o", $deviceTracePath,
                "-t", "${TraceDurationSeconds}s",
                "--app", $PackageName,
                "sched", "freq", "idle", "am", "wm", "gfx", "view", "binder_driver", "hal", "dalvik"
            ) | Out-Null
        }

        if ($flow.Id -eq "01_cold_open_notes") {
            Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "am", "force-stop", $PackageName) | Out-Null
            Invoke-Adb -Arguments @(
                "-s", $resolvedSerial, "shell", "am", "start", "-W",
                "-n", $LaunchActivity,
                "-a", "android.intent.action.MAIN",
                "-c", "android.intent.category.LAUNCHER"
            ) | Out-Null
        }

        Read-Host "Perform the flow now, then press Enter to collect artifacts"
        Ensure-DeviceAwakeAndUnlocked -Serial $resolvedSerial

        if (-not $SkipPerfetto) {
            Wait-ForDeviceFileStable -Serial $resolvedSerial -DevicePath $deviceTracePath
            Invoke-Adb -Arguments @("-s", $resolvedSerial, "pull", $deviceTracePath, (Join-Path $flowDir "$($flow.Id).pftrace")) | Out-Null
        }

        if (-not $SkipGfxinfo) {
            Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "dumpsys", "gfxinfo", $PackageName) | Set-Content -Path (Join-Path $flowDir "gfxinfo.txt")
            Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "dumpsys", "gfxinfo", $PackageName, "framestats") | Set-Content -Path (Join-Path $flowDir "gfxinfo-framestats.txt")
        }

        if (-not $SkipMeminfo) {
            Invoke-Adb -Arguments @("-s", $resolvedSerial, "shell", "dumpsys", "meminfo", $PackageName) | Set-Content -Path (Join-Path $flowDir "meminfo.txt")
        }

        Invoke-Adb -Arguments @("-s", $resolvedSerial, "logcat", "-d", "-v", "threadtime", "-t", "400") | Set-Content -Path (Join-Path $flowDir "logcat.txt")
        Write-Host "Saved $($flow.Title) artifacts to $flowDir" -ForegroundColor Green
    }
}
finally {
    Set-DeviceStayAwake -Serial $resolvedSerial -Enabled $false
}

Write-Host ""
Write-Host "Baseline capture complete." -ForegroundColor Green
Write-Host "Review baseline-summary.md in $runDir and fill in the verdicts after opening the traces in DevTools/Perfetto."
