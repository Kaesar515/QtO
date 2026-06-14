param(
    [Parameter(Mandatory = $true)]
    [string]$RunnerPath,
    [Parameter(Mandatory = $true)]
    [string]$ModelPath,
    [int]$RepeatCount = 3,
    [string]$PromptFile = "",
    [string]$OutputRoot = ""
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($PromptFile)) {
    $PromptFile = Join-Path $PSScriptRoot "smoke-prompts.jsonl"
}
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $PSScriptRoot "..\..\tmp\windows-ai-lab\prompt-matrix"
}

function Resolve-AbsoluteFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Label
    )

    $fullPath = [System.IO.Path]::GetFullPath($Path)
    if (-not (Test-Path $fullPath)) {
        throw "$Label was not found: $fullPath"
    }

    $item = Get-Item -LiteralPath $fullPath
    if ($item.PSIsContainer) {
        throw "$Label must be a file: $fullPath"
    }

    return $fullPath
}

function Resolve-AbsoluteDirectoryPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    return [System.IO.Path]::GetFullPath($Path)
}

function Invoke-CapturedProcess {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,
        [Parameter(Mandatory = $true)]
        [string[]]$ArgumentList
    )

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = New-Object System.Diagnostics.ProcessStartInfo
    $process.StartInfo.FileName = $FilePath
    $quotedArguments = foreach ($argument in $ArgumentList) {
        if ($argument -match '[\s"]') {
            '"' + ($argument -replace '"', '\"') + '"'
        } else {
            $argument
        }
    }
    $process.StartInfo.Arguments = [string]::Join(' ', $quotedArguments)
    $process.StartInfo.UseShellExecute = $false
    $process.StartInfo.RedirectStandardOutput = $true
    $process.StartInfo.RedirectStandardError = $true
    $process.StartInfo.CreateNoWindow = $true

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    [void]$process.Start()
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrTask = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $stdout = $stdoutTask.GetAwaiter().GetResult()
    $stderr = $stderrTask.GetAwaiter().GetResult()
    $stopwatch.Stop()

    return [pscustomobject]@{
        ExitCode  = $process.ExitCode
        Stdout    = $stdout
        Stderr    = $stderr
        ElapsedMs = [int64][Math]::Round($stopwatch.Elapsed.TotalMilliseconds)
    }
}

$resolvedRunnerPath = Resolve-AbsoluteFile -Path $RunnerPath -Label "RunnerPath"
$resolvedModelPath = Resolve-AbsoluteFile -Path $ModelPath -Label "ModelPath"
$resolvedPromptFile = Resolve-AbsoluteFile -Path $PromptFile -Label "PromptFile"
$resolvedOutputRoot = Resolve-AbsoluteDirectoryPath -Path $OutputRoot

if ([System.IO.Path]::GetExtension($resolvedModelPath).ToLowerInvariant() -ne ".litertlm") {
    throw "ModelPath must point to a .litertlm file: $resolvedModelPath"
}
if ($RepeatCount -le 0) {
    throw "RepeatCount must be greater than zero."
}

$runnerDirectory = Split-Path -Parent $resolvedRunnerPath
if (-not (Test-Path $runnerDirectory)) {
    throw "Runner directory was not found: $runnerDirectory"
}
$runtimeDirectory = Join-Path $runnerDirectory "runtime\\x64"
if (-not (Test-Path $runtimeDirectory)) {
    $runtimeDirectory = $runnerDirectory
}

$promptCases = Get-Content -LiteralPath $resolvedPromptFile |
    Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
    ForEach-Object { $_ | ConvertFrom-Json }

if (-not $promptCases) {
    throw "PromptFile did not contain any JSONL cases: $resolvedPromptFile"
}

[void](New-Item -ItemType Directory -Path $resolvedOutputRoot -Force)
$timestamp = (Get-Date).ToUniversalTime().ToString("yyyyMMddTHHmmssZ")
$runRoot = Join-Path $resolvedOutputRoot $timestamp
[void](New-Item -ItemType Directory -Path $runRoot -Force)

$gitCommit = (& git -C (Resolve-AbsoluteDirectoryPath -Path "$PSScriptRoot\..\..") rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($gitCommit)) {
    throw "Failed to resolve git commit for prompt matrix evidence."
}

$results = New-Object System.Collections.Generic.List[object]
$passCount = 0
$failureCount = 0
$containsComparison = [System.StringComparison]::OrdinalIgnoreCase

foreach ($promptCase in $promptCases) {
    if ([string]::IsNullOrWhiteSpace($promptCase.id) -or
        [string]::IsNullOrWhiteSpace($promptCase.prompt) -or
        [string]::IsNullOrWhiteSpace($promptCase.expectedContains)) {
        throw "Each prompt case must define id, prompt, and expectedContains."
    }

    for ($attempt = 1; $attempt -le $RepeatCount; $attempt++) {
        $execution = Invoke-CapturedProcess -FilePath $resolvedRunnerPath -ArgumentList @(
            "--runtime_dir", $runtimeDirectory,
            "--model_path", $resolvedModelPath,
            "--prompt", [string]$promptCase.prompt,
            "--timeout_seconds", "60"
        )

        $stdoutPath = Join-Path $runRoot ("{0}-run{1}.stdout.txt" -f $promptCase.id, $attempt)
        $stderrPath = Join-Path $runRoot ("{0}-run{1}.stderr.txt" -f $promptCase.id, $attempt)
        Set-Content -LiteralPath $stdoutPath -Value $execution.Stdout -NoNewline
        Set-Content -LiteralPath $stderrPath -Value $execution.Stderr -NoNewline

        $runnerPayload = $null
        $runnerError = $null
        try {
            $runnerPayload = $execution.Stdout | ConvertFrom-Json
        }
        catch {
            $runnerError = "Runner stdout was not valid JSON."
        }

        $responseText = if ($runnerPayload -ne $null -and $runnerPayload.PSObject.Properties.Name -contains 'responseText') {
            [string]$runnerPayload.responseText
        } else {
            ""
        }
        $responseBytes = [System.Text.Encoding]::UTF8.GetByteCount($responseText)
        $containsExpected = -not [string]::IsNullOrEmpty($responseText) -and
            $responseText.IndexOf(
                [string]$promptCase.expectedContains,
                $containsComparison
            ) -ge 0
        $casePassed = $execution.ExitCode -eq 0 -and
            $runnerError -eq $null -and
            $runnerPayload.ok -eq $true -and
            -not [string]::IsNullOrEmpty($responseText) -and
            $containsExpected

        if ($casePassed) {
            $passCount += 1
        } else {
            $failureCount += 1
        }

        $resultRecord = [ordered]@{
            promptId          = [string]$promptCase.id
            repeatIndex       = $attempt
            gitCommit         = $gitCommit
            exitCode          = $execution.ExitCode
            elapsedMs         = $execution.ElapsedMs
            expectedContains  = [string]$promptCase.expectedContains
            responseBytes     = $responseBytes
            passed            = $casePassed
            stdoutPath        = $stdoutPath
            stderrPath        = $stderrPath
            runnerJson        = $runnerPayload
            failureReason     = if ($casePassed) {
                $null
            } elseif ($runnerError -ne $null) {
                $runnerError
            } elseif ($execution.ExitCode -ne 0) {
                "Runner exited with code $($execution.ExitCode)."
            } elseif (-not $runnerPayload.ok) {
                "Runner reported ok=false."
            } elseif ([string]::IsNullOrEmpty($responseText)) {
                "Runner responseText was empty."
            } else {
                "responseText did not contain expectedContains."
            }
        }
        $results.Add([pscustomobject]$resultRecord)
    }
}

$elapsedValues = $results | ForEach-Object { [double]$_.elapsedMs } | Sort-Object
$responseByteValues = $results | ForEach-Object { [double]$_.responseBytes } | Sort-Object

function Get-MedianValue {
    param(
        [Parameter(Mandatory = $true)]
        [double[]]$Values
    )

    if ($Values.Count -eq 0) {
        return 0
    }

    $middle = [int]($Values.Count / 2)
    if ($Values.Count % 2 -eq 1) {
        return $Values[$middle]
    }

    return ($Values[$middle - 1] + $Values[$middle]) / 2.0
}

$summary = [ordered]@{
    schemaVersion      = 1
    gitCommit          = $gitCommit
    runnerPath         = $resolvedRunnerPath
    modelPath          = $resolvedModelPath
    promptFile         = $resolvedPromptFile
    repeatCount        = $RepeatCount
    caseCount          = $promptCases.Count
    executionCount     = $results.Count
    passCount          = $passCount
    failureCount       = $failureCount
    medianElapsedMs    = [double](Get-MedianValue -Values $elapsedValues)
    medianResponseBytes = [double](Get-MedianValue -Values $responseByteValues)
    results            = $results
}

$summaryPath = Join-Path $runRoot "summary.json"
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $summaryPath

Write-Host "Prompt matrix evidence written to $runRoot"
Write-Host "summary.json: $summaryPath"
Write-Host "passCount=$passCount failureCount=$failureCount"

if ($failureCount -gt 0) {
    exit 1
}
