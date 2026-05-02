param(
    [string]$Package = "com.mindflow.mind_flow",
    [string]$Activity = "com.mindflow.mind_flow/.MainActivity",
    [int]$DurationSeconds = 60,
    [string]$Serial
)

$ErrorActionPreference = "Stop"
$scriptVersion = "2026-05-02.2"

function Invoke-Adb {
    param(
        [string[]]$Arguments,
        [string]$OutputPath
    )

    if ($Serial) {
        $Arguments = @("-s", $Serial) + $Arguments
    }

    $stdoutPath = [System.IO.Path]::GetTempFileName()
    $stderrPath = [System.IO.Path]::GetTempFileName()
    try {
        $process = Start-Process `
            -FilePath "adb" `
            -ArgumentList $Arguments `
            -NoNewWindow `
            -Wait `
            -PassThru `
            -RedirectStandardOutput $stdoutPath `
            -RedirectStandardError $stderrPath

        $stdout = if (Test-Path $stdoutPath) { Get-Content $stdoutPath } else { @() }
        $stderr = if (Test-Path $stderrPath) { Get-Content $stderrPath } else { @() }
        $combinedOutput = @($stdout + $stderr)

        if ($OutputPath) {
            $combinedOutput | Out-File -FilePath $OutputPath -Encoding utf8
        } else {
            foreach ($line in $combinedOutput) {
                Write-Host $line
            }
        }

        if ($process.ExitCode -ne 0) {
            throw "adb $($Arguments -join ' ') failed."
        }
    } finally {
        Remove-Item $stdoutPath, $stderrPath -ErrorAction SilentlyContinue
    }

}

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$outDir = "C:\NoteAppProject\artifacts\perf\non_ai_baseline_$timestamp"

New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Write-Host "Checking connected device..."
Write-Host "QtO quick baseline script version: $scriptVersion"
Invoke-Adb -Arguments @("devices") -OutputPath (Join-Path $outDir "adb_devices.txt")

Write-Host "Output directory:"
Write-Host $outDir

Write-Host "Clearing logcat..."
Invoke-Adb -Arguments @("logcat", "-c")

Write-Host "Force stopping app..."
Invoke-Adb -Arguments @("shell", "am", "force-stop", $Package)

Write-Host "Resetting gfxinfo..."
Invoke-Adb -Arguments @("shell", "dumpsys", "gfxinfo", $Package, "reset")

Write-Host "Starting app..."
Invoke-Adb -Arguments @("shell", "am", "start", "-n", $Activity) -OutputPath (Join-Path $outDir "start.txt")

Write-Host ""
Write-Host "Manual scenario to perform during capture:"
Write-Host "1. Notes -> Tasks -> Routine -> Stats -> Inbox -> Notes"
Write-Host "2. Scroll Notes list slowly and quickly"
Write-Host "3. Open note editor and close it"
Write-Host "4. Open settings drawer and close it"
Write-Host "5. Open Settings full screen and go back"
Write-Host ""
Write-Host "Perfetto capture starts now for $DurationSeconds seconds."

$traceRemote = "/data/misc/perfetto-traces/qto_non_ai_baseline.perfetto-trace"

Invoke-Adb -Arguments @(
    "shell",
    "perfetto",
    "-t", "${DurationSeconds}s",
    "-o", $traceRemote,
    "sched", "freq", "idle", "am", "wm", "gfx", "view", "input", "res", "memory"
)

Write-Host "Pulling Perfetto trace..."
Invoke-Adb -Arguments @("pull", $traceRemote, (Join-Path $outDir "perfetto_trace.perfetto-trace")) -OutputPath (Join-Path $outDir "perfetto_pull.txt")

Write-Host "Capturing gfxinfo..."
Invoke-Adb -Arguments @("shell", "dumpsys", "gfxinfo", $Package) -OutputPath (Join-Path $outDir "gfxinfo.txt")

Write-Host "Capturing meminfo..."
Invoke-Adb -Arguments @("shell", "dumpsys", "meminfo", $Package) -OutputPath (Join-Path $outDir "meminfo.txt")

Write-Host "Capturing short logcat..."
Invoke-Adb -Arguments @("logcat", "-d", "-v", "time", "-t", "1500") -OutputPath (Join-Path $outDir "logcat_tail.txt")

Write-Host "Taking screenshot..."
if ($Serial) {
    & adb -s $Serial exec-out screencap -p > (Join-Path $outDir "final_screen.png")
} else {
    & adb exec-out screencap -p > (Join-Path $outDir "final_screen.png")
}
if ($LASTEXITCODE -ne 0) {
    throw "adb screencap failed."
}

Write-Host "Creating baseline summary..."
@"
# QtO V3 Non-AI Performance Baseline

Timestamp: $timestamp
Package: $Package
Duration: $DurationSeconds seconds

## Manual scenario performed
- [ ] Notes -> Tasks -> Routine -> Stats -> Inbox -> Notes
- [ ] Notes list scrolling
- [ ] Note editor open/close
- [ ] Settings drawer open/close
- [ ] Settings full screen open/back

## Artifact set
- perfetto_trace.perfetto-trace
- gfxinfo.txt
- meminfo.txt
- logcat_tail.txt
- final_screen.png
- adb_devices.txt
- start.txt

## Verdict

### 1. Tab switching
Result:
Evidence:
Decision:

### 2. Notes scrolling
Result:
Evidence:
Decision:

### 3. Editor open/close
Result:
Evidence:
Decision:

### 4. Settings/dialog performance
Result:
Evidence:
Decision:

### 5. Memory
Result:
Evidence:
Decision:

### 6. Remaining optimization decision
Evidence-backed changes:
- 

Speculative changes to avoid:
- 
"@ | Out-File (Join-Path $outDir "baseline_summary.md") -Encoding utf8

Write-Host ""
Write-Host "Done. Artifacts saved in:"
Write-Host $outDir
