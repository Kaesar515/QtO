param(
    [Parameter(Mandatory = $true, ParameterSetName = 'run')]
    [ValidateSet('smoke', 'coverage')]
    [string]$Mode,

    [Parameter(Mandatory = $true, ParameterSetName = 'run')]
    [Parameter(Mandatory = $true, ParameterSetName = 'baseline')]
    [string]$BaselineEnvelopePath,

    [Parameter(Mandatory = $true, ParameterSetName = 'baseline')]
    [switch]$CreateAndroidBaselineEnvelope,

    [Parameter(Mandatory = $true, ParameterSetName = 'baseline')]
    [string]$AndroidReportPath,

    [string]$ModelPath = 'C:\modelsForProject\gemma-4-E2B-it.litertlm',

    [string]$OutputRoot = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Resolve-AbsoluteFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Label
    )

    $fullPath = [System.IO.Path]::GetFullPath($Path)
    if (-not (Test-Path -LiteralPath $fullPath)) {
        throw "$Label was not found: $fullPath"
    }

    $item = Get-Item -LiteralPath $fullPath
    if ($item.PSIsContainer) {
        throw "$Label must be a file: $fullPath"
    }

    return $item.FullName
}

function Resolve-AbsoluteDirectoryPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    return [System.IO.Path]::GetFullPath($Path)
}

function Ensure-ParentDirectory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $parent = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($parent)) {
        [void](New-Item -ItemType Directory -Path $parent -Force)
    }
}

function Get-RepoRoot {
    return Resolve-AbsoluteDirectoryPath -Path (Join-Path $PSScriptRoot '..\..')
}

function Get-GitCommit {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepoRoot
    )

    $commit = (& git -C $RepoRoot rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($commit)) {
        throw 'Failed to resolve git commit.'
    }

    return $commit
}

function ConvertTo-NormalizedRelativePath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepoRoot,
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $normalizedRoot = [System.IO.Path]::GetFullPath($RepoRoot)
    $normalizedPath = [System.IO.Path]::GetFullPath($Path)
    $rootWithSeparator = if ($normalizedRoot.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $normalizedRoot
    } else {
        $normalizedRoot + [System.IO.Path]::DirectorySeparatorChar
    }
    $rootUri = New-Object System.Uri($rootWithSeparator)
    $pathUri = New-Object System.Uri($normalizedPath)
    $relativeUri = $rootUri.MakeRelativeUri($pathUri)
    return ([System.Uri]::UnescapeDataString($relativeUri.ToString()) -replace '\\', '/')
}

function Get-PromptHashPaths {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepoRoot
    )

    $paths = New-Object System.Collections.Generic.List[string]
    $paths.Add((Join-Path $RepoRoot 'native\ai_core\include\prompt_templates.h'))
    $paths.Add((Join-Path $RepoRoot 'lib\ai\application\ai_note_processor.dart'))

    $assetPaths = & git -C $RepoRoot ls-files assets/prompts
    if ($LASTEXITCODE -ne 0) {
        throw 'Failed to enumerate assets/prompts files.'
    }

    foreach ($assetPath in $assetPaths) {
        if (-not [string]::IsNullOrWhiteSpace($assetPath)) {
            $paths.Add((Join-Path $RepoRoot $assetPath))
        }
    }

    return $paths
}

function Get-PromptFileSha256Map {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepoRoot
    )

    $hashMap = [ordered]@{}
    foreach ($path in (Get-PromptHashPaths -RepoRoot $RepoRoot)) {
        if (-not (Test-Path -LiteralPath $path)) {
            throw "Prompt file was not found: $path"
        }
        $relativePath = ConvertTo-NormalizedRelativePath -RepoRoot $RepoRoot -Path $path
        $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant()
        $hashMap[$relativePath] = $hash
    }

    return $hashMap
}

function ConvertFrom-JsonFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    return Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
}

function ConvertTo-StringMap {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Value
    )

    $map = @{}
    if ($Value -is [hashtable]) {
        foreach ($entry in $Value.GetEnumerator()) {
            $map[[string]$entry.Key] = [string]$entry.Value
        }
        return $map
    }

    foreach ($property in $Value.PSObject.Properties) {
        $map[[string]$property.Name] = [string]$property.Value
    }
    return $map
}

function Compare-OrderedMaps {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Actual,
        [Parameter(Mandatory = $true)]
        [hashtable]$Expected
    )

    if ($Actual.Count -ne $Expected.Count) {
        return $false
    }

    foreach ($key in $Expected.Keys) {
        if (-not $Actual.ContainsKey($key)) {
            return $false
        }
        if ([string]$Actual[$key] -ne [string]$Expected[$key]) {
            return $false
        }
    }

    return $true
}

function Assert-PathWithinRoot {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath,
        [Parameter(Mandatory = $true)]
        [string]$CandidatePath,
        [Parameter(Mandatory = $true)]
        [string]$Label
    )

    $root = [System.IO.Path]::GetFullPath($RootPath)
    $candidate = [System.IO.Path]::GetFullPath($CandidatePath)
    $rootWithSeparator = if ($root.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $root
    } else {
        $root + [System.IO.Path]::DirectorySeparatorChar
    }

    if ($candidate -ne $root -and -not $candidate.StartsWith($rootWithSeparator, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "$Label must stay within $root. Actual: $candidate"
    }
}

function Invoke-CapturedProcess {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,
        [Parameter(Mandatory = $true)]
        [string[]]$ArgumentList,
        [Parameter(Mandatory = $true)]
        [string]$WorkingDirectory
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
    $process.StartInfo.WorkingDirectory = $WorkingDirectory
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

function Get-NewScenarioReport {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DiagnosticsDir
    )

    $report = Get-ChildItem -LiteralPath $DiagnosticsDir -File |
        Where-Object {
            $_.Name -like 'mindflow_ai_scenario_report_*.json'
        } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1

    if ($null -eq $report) {
        throw "No scenario report was created under $DiagnosticsDir"
    }

    return $report.FullName
}

function Copy-EvidenceFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourcePath,
        [Parameter(Mandatory = $true)]
        [string]$DestinationDirectory
    )

    if (-not (Test-Path -LiteralPath $SourcePath)) {
        return $null
    }

    [void](New-Item -ItemType Directory -Path $DestinationDirectory -Force)
    $destinationPath = Join-Path $DestinationDirectory ([System.IO.Path]::GetFileName($SourcePath))
    Copy-Item -LiteralPath $SourcePath -Destination $destinationPath -Force
    return $destinationPath
}

$repoRoot = Get-RepoRoot
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $repoRoot 'tmp\windows-ai-lab\app-golden'
}
$resolvedOutputRoot = Resolve-AbsoluteDirectoryPath -Path $OutputRoot
[void](New-Item -ItemType Directory -Path $resolvedOutputRoot -Force)

if ($PSCmdlet.ParameterSetName -eq 'baseline') {
    $resolvedAndroidReportPath = Resolve-AbsoluteFile -Path $AndroidReportPath -Label 'AndroidReportPath'
    $resolvedBaselineEnvelopePath = [System.IO.Path]::GetFullPath($BaselineEnvelopePath)
    $baselineParent = Split-Path -Parent $resolvedBaselineEnvelopePath
    if ([string]::IsNullOrWhiteSpace($baselineParent)) {
        throw 'BaselineEnvelopePath must include a file name.'
    }

    $androidReport = ConvertFrom-JsonFile -Path $resolvedAndroidReportPath
    if ([string]$androidReport.reportType -ne 'golden_note_certification') {
        throw 'AndroidReportPath must contain a golden_note_certification report.'
    }
    if ([int]$androidReport.scenarioCount -ne 42) {
        throw 'AndroidReportPath must contain scenarioCount=42.'
    }

    $baselineEnvelope = [ordered]@{
        schemaVersion   = 1
        platform        = 'android'
        gitCommit       = Get-GitCommit -RepoRoot $repoRoot
        scenarioCount   = [int]$androidReport.scenarioCount
        promptFileSha256 = Get-PromptFileSha256Map -RepoRoot $repoRoot
        report          = $androidReport
    }

    Ensure-ParentDirectory -Path $resolvedBaselineEnvelopePath
    $baselineEnvelope |
        ConvertTo-Json -Depth 12 |
        Set-Content -LiteralPath $resolvedBaselineEnvelopePath

    Write-Host "Android baseline envelope written to $resolvedBaselineEnvelopePath"
    exit 0
}

$resolvedBaselineEnvelopePath = Resolve-AbsoluteFile -Path $BaselineEnvelopePath -Label 'BaselineEnvelopePath'
$resolvedModelPath = Resolve-AbsoluteFile -Path $ModelPath -Label 'ModelPath'
if ([System.IO.Path]::GetExtension($resolvedModelPath).ToLowerInvariant() -ne '.litertlm') {
    throw "ModelPath must point to a .litertlm file: $resolvedModelPath"
}

$baselineEnvelope = ConvertFrom-JsonFile -Path $resolvedBaselineEnvelopePath
if ([int]$baselineEnvelope.schemaVersion -ne 1) {
    throw 'Baseline envelope schemaVersion must be 1.'
}
if ([string]$baselineEnvelope.platform -ne 'android') {
    throw 'Baseline envelope platform must be android.'
}
if ([int]$baselineEnvelope.scenarioCount -ne 42) {
    throw 'Baseline envelope scenarioCount must be 42.'
}

$currentCommit = Get-GitCommit -RepoRoot $repoRoot
if ([string]$baselineEnvelope.gitCommit -ne $currentCommit) {
    throw "Baseline envelope git commit mismatch. Expected $currentCommit but found $($baselineEnvelope.gitCommit)."
}

$currentPromptHashes = Get-PromptFileSha256Map -RepoRoot $repoRoot
    $expectedPromptHashes = ConvertTo-StringMap -Value $baselineEnvelope.promptFileSha256
if (-not (Compare-OrderedMaps -Actual $currentPromptHashes -Expected $expectedPromptHashes)) {
    throw 'Baseline envelope promptFileSha256 does not match the current checkout.'
}

$windowsRuntimePath = Join-Path $repoRoot 'windows\ai_runtime\x64\mindflow_ai.dll'
if (-not (Test-Path -LiteralPath $windowsRuntimePath)) {
    throw "Staged Windows runtime was not found: $windowsRuntimePath"
}

$timestamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
$runRoot = Join-Path $resolvedOutputRoot $timestamp
[void](New-Item -ItemType Directory -Path $runRoot -Force)
Assert-PathWithinRoot -RootPath $resolvedOutputRoot -CandidatePath $runRoot -Label 'RunRoot'

$testRoot = Join-Path $resolvedOutputRoot ("{0}-root" -f $timestamp)
[void](New-Item -ItemType Directory -Path $testRoot -Force)
Assert-PathWithinRoot -RootPath $resolvedOutputRoot -CandidatePath $testRoot -Label 'TestRoot'

$localFlutterCandidate = Join-Path $repoRoot 'tools\flutter\bin\flutter.bat'
$fallbackFlutterCandidate = 'C:\NoteAppProject\tools\flutter\bin\flutter.bat'
$flutterCandidate = if (Test-Path -LiteralPath $localFlutterCandidate) {
    $localFlutterCandidate
} else {
    $fallbackFlutterCandidate
}
$flutterPath = Resolve-AbsoluteFile -Path $flutterCandidate -Label 'FlutterPath'
$flutterArgs = @(
    'test',
    'integration_test\windows_ai_golden_suite_test.dart',
    '-d', 'windows',
    "--dart-define=MIND_FLOW_WINDOWS_AI_SUITE=$Mode",
    "--dart-define=MIND_FLOW_WINDOWS_AI_MODEL_PATH=$resolvedModelPath",
    "--dart-define=MIND_FLOW_WINDOWS_AI_TEST_ROOT=$testRoot"
)

$execution = $null
try {
    $execution = Invoke-CapturedProcess -FilePath $flutterPath -ArgumentList $flutterArgs -WorkingDirectory $repoRoot

    $stdoutPath = Join-Path $runRoot 'flutter-test.stdout.txt'
    $stderrPath = Join-Path $runRoot 'flutter-test.stderr.txt'
    Set-Content -LiteralPath $stdoutPath -Value $execution.Stdout -NoNewline
    Set-Content -LiteralPath $stderrPath -Value $execution.Stderr -NoNewline

    if ($execution.ExitCode -ne 0) {
        throw "flutter test exited with code $($execution.ExitCode)."
    }

    $diagnosticsDir = Join-Path $testRoot 'app_support\diagnostics'
    if (-not (Test-Path -LiteralPath $diagnosticsDir)) {
        throw "Diagnostics directory was not created: $diagnosticsDir"
    }

    $scenarioReportPath = Get-NewScenarioReport -DiagnosticsDir $diagnosticsDir
    $scenarioReport = ConvertFrom-JsonFile -Path $scenarioReportPath
    $scenarioMarkdownPath = [System.IO.Path]::ChangeExtension($scenarioReportPath, '.md')
    $diagnosticsExportPath = (Get-ChildItem -LiteralPath $diagnosticsDir -File |
        Where-Object { $_.Name -like 'mindflow_diagnostics_export_*.md' } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1).FullName

    Assert-PathWithinRoot -RootPath $testRoot -CandidatePath $scenarioReportPath -Label 'Scenario report'
    Assert-PathWithinRoot -RootPath $testRoot -CandidatePath $scenarioMarkdownPath -Label 'Scenario markdown'
    if (-not [string]::IsNullOrWhiteSpace($diagnosticsExportPath)) {
        Assert-PathWithinRoot -RootPath $testRoot -CandidatePath $diagnosticsExportPath -Label 'Diagnostics export'
    }

    $evidenceDir = Join-Path $runRoot 'evidence'
    $copiedScenarioReport = Copy-EvidenceFile -SourcePath $scenarioReportPath -DestinationDirectory $evidenceDir
    $copiedScenarioMarkdown = Copy-EvidenceFile -SourcePath $scenarioMarkdownPath -DestinationDirectory $evidenceDir
    $copiedDiagnosticsExport = if (-not [string]::IsNullOrWhiteSpace($diagnosticsExportPath)) {
        Copy-EvidenceFile -SourcePath $diagnosticsExportPath -DestinationDirectory $evidenceDir
    } else {
        $null
    }

    $baselineReport = $baselineEnvelope.report
    if ([string]$scenarioReport.reportType -ne 'golden_note_certification') {
        throw 'Scenario reportType must be golden_note_certification.'
    }
    if ([string]$scenarioReport.mode -ne "$($Mode)_sequential") {
        throw "Scenario mode mismatch. Expected ${Mode}_sequential but found $($scenarioReport.mode)."
    }
    if ([int]$scenarioReport.scenarioCount -le 0) {
        throw 'Scenario report must contain at least one case.'
    }

    $runtimeFailureCount = [int]$scenarioReport.evaluationSummary.runtime.failure
    $qualityPassCount = [int]$scenarioReport.passed
    $baselineQualityPassCount = [int]$baselineReport.passed
    $qualityRegression = $qualityPassCount -lt $baselineQualityPassCount

    $failureClasses = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::Ordinal)
    foreach ($result in $scenarioReport.results) {
        foreach ($failureClass in @($result.evaluation.qualityFailureClasses)) {
            if (-not [string]::IsNullOrWhiteSpace([string]$failureClass)) {
                [void]$failureClasses.Add([string]$failureClass)
            }
        }
    }

    $summary = [ordered]@{
        schemaVersion          = 1
        gitCommit              = $currentCommit
        mode                   = $Mode
        flutterExitCode        = $execution.ExitCode
        elapsedMs              = $execution.ElapsedMs
        scenarioCount          = [int]$scenarioReport.scenarioCount
        passCount              = $qualityPassCount
        failureCount           = [int]$scenarioReport.failed
        runtimeFailureCount    = $runtimeFailureCount
        qualityRegression      = $qualityRegression
        baselinePassCount      = $baselineQualityPassCount
        promptFileSha256       = $currentPromptHashes
        failureClasses         = @($failureClasses | Sort-Object)
        scenarioReportPath     = $copiedScenarioReport
        scenarioMarkdownPath   = $copiedScenarioMarkdown
        diagnosticsExportPath  = $copiedDiagnosticsExport
        stdoutPath             = $stdoutPath
        stderrPath             = $stderrPath
    }
    $summaryPath = Join-Path $runRoot 'summary.json'
    $summary | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $summaryPath

    Write-Host "Windows AI golden-suite evidence written to $runRoot"
    Write-Host "summary.json: $summaryPath"
    Write-Host "passCount=$qualityPassCount failureCount=$($scenarioReport.failed) runtimeFailureCount=$runtimeFailureCount baselinePassCount=$baselineQualityPassCount"

    if ($runtimeFailureCount -gt 0) {
        throw 'Runtime failures were detected in the Windows scenario report.'
    }
    if ($qualityRegression) {
        throw "Windows quality regressed against the accepted Android baseline. Windows passes=$qualityPassCount baseline passes=$baselineQualityPassCount."
    }
}
finally {
    if (Test-Path -LiteralPath $testRoot) {
        Assert-PathWithinRoot -RootPath $resolvedOutputRoot -CandidatePath $testRoot -Label 'TestRoot cleanup'
        Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
