param(
    [Parameter(ParameterSetName = "Bundle", Mandatory = $true)]
    [string]$BundleDir,
    [Parameter(ParameterSetName = "Package", Mandatory = $true)]
    [string]$PackageDir,
    [Parameter(ParameterSetName = "Package")]
    [switch]$ReadOnly,
    [switch]$RequireMindflowRuntime
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$RequiredLiteRtExports = @(
    "litert_lm_set_min_log_level",
    "litert_lm_engine_settings_create",
    "litert_lm_engine_settings_delete",
    "litert_lm_engine_settings_set_max_num_tokens",
    "litert_lm_engine_settings_set_parallel_file_section_loading",
    "litert_lm_engine_create",
    "litert_lm_engine_delete",
    "litert_lm_engine_create_session",
    "litert_lm_session_config_create",
    "litert_lm_session_config_delete",
    "litert_lm_session_config_set_apply_prompt_template",
    "litert_lm_session_config_set_max_output_tokens",
    "litert_lm_session_config_set_sampler_params",
    "litert_lm_conversation_config_create",
    "litert_lm_conversation_config_delete",
    "litert_lm_conversation_config_set_session_config",
    "litert_lm_conversation_config_set_system_message",
    "litert_lm_conversation_create",
    "litert_lm_conversation_delete",
    "litert_lm_conversation_send_message",
    "litert_lm_conversation_send_message_stream",
    "litert_lm_conversation_render_message_to_string",
    "litert_lm_conversation_cancel_process",
    "litert_lm_conversation_get_benchmark_info",
    "litert_lm_session_delete",
    "litert_lm_session_generate_content",
    "litert_lm_session_generate_content_stream",
    "litert_lm_session_run_prefill",
    "litert_lm_session_run_decode",
    "litert_lm_session_cancel_process",
    "litert_lm_session_get_benchmark_info",
    "litert_lm_responses_delete",
    "litert_lm_responses_get_num_candidates",
    "litert_lm_responses_get_response_text_at",
    "litert_lm_json_response_delete",
    "litert_lm_json_response_get_string",
    "litert_lm_benchmark_info_delete",
    "litert_lm_benchmark_info_get_time_to_first_token",
    "litert_lm_benchmark_info_get_total_init_time_in_second",
    "litert_lm_benchmark_info_get_num_prefill_turns",
    "litert_lm_benchmark_info_get_num_decode_turns",
    "litert_lm_benchmark_info_get_prefill_token_count_at",
    "litert_lm_benchmark_info_get_prefill_tokens_per_sec_at",
    "litert_lm_benchmark_info_get_decode_token_count_at",
    "litert_lm_benchmark_info_get_decode_tokens_per_sec_at"
)

$RequiredMindflowRuntimeFiles = @(
    "mindflow_ai.dll",
    "llama.dll",
    "ggml.dll",
    "ggml-base.dll",
    "ggml-cpu.dll"
)

function Resolve-AbsoluteDirectory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw "Path must not be empty."
    }
    if (-not [System.IO.Path]::IsPathRooted($Path)) {
        throw "Path must be absolute: $Path"
    }
    $fullPath = [System.IO.Path]::GetFullPath($Path)
    if (-not (Test-Path $fullPath)) {
        throw "Directory was not found: $fullPath"
    }
    $item = Get-Item -LiteralPath $fullPath
    if (-not $item.PSIsContainer) {
        throw "Path must be a directory: $fullPath"
    }
    return $fullPath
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

function Get-DllExports {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DumpbinPath,
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    $output = & $DumpbinPath /exports $LibraryPath
    if ($LASTEXITCODE -ne 0) {
        throw "dumpbin /exports failed for $LibraryPath"
    }

    $exports = foreach ($line in $output) {
        if ($line -match '^\s*\d+\s+[0-9A-F]+\s+[0-9A-F]+\s+([A-Za-z0-9_@.$?]+)\b') {
            $Matches[1]
        }
    }

    return @($exports | Sort-Object -Unique)
}

function Get-DllDependents {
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

    $dependents = foreach ($line in $output) {
        $trimmed = $line.Trim()
        if ($trimmed -match '^[A-Za-z0-9_.-]+\.dll$') {
            $trimmed
        }
    }

    return @($dependents | Sort-Object -Unique)
}

function Assert-NoForbiddenFiles {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $forbidden = Get-ChildItem -Path $RootPath -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Extension -in @(".litertlm", ".gguf", ".exe") -or
            $_.FullName -match '(?i)(\\source\\|\\sources\\|\\evidence\\|\\upstream-proof\\)'
        }

    if ($forbidden) {
        $paths = $forbidden | Select-Object -ExpandProperty FullName
        throw "Forbidden bundle contents were found:`n$($paths -join "`n")"
    }
}

function Get-TargetBundleRoot {
    if ($PSCmdlet.ParameterSetName -eq "Bundle") {
        return Resolve-AbsoluteDirectory -Path $BundleDir
    }

    if (-not $ReadOnly) {
        throw "-ReadOnly is required with -PackageDir."
    }

    $resolvedPackageDir = Resolve-AbsoluteDirectory -Path $PackageDir
    $candidate = Join-Path $resolvedPackageDir "ai_runtime\x64"
    if (-not (Test-Path $candidate)) {
        throw "Packaged runtime directory was not found: $candidate"
    }
    return (Resolve-AbsoluteDirectory -Path $candidate)
}

function Assert-RequiredFiles {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $requiredNames = @(
        "litert_lm_c_api.dll",
        "libLiteRt.dll",
        "libGemmaModelConstraintProvider.dll"
    )
    if ($RequireMindflowRuntime) {
        $requiredNames += $RequiredMindflowRuntimeFiles
    }

    foreach ($name in $requiredNames) {
        if (-not (Test-Path (Join-Path $RootPath $name))) {
            throw "Required runtime file was not found: $name"
        }
    }
}

function Get-ManifestEntries {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $entries = Get-ChildItem -Path $RootPath -File -Filter "*.dll" |
        Sort-Object Name |
        ForEach-Object {
            [pscustomobject]@{
                name = $_.Name
                size = $_.Length
                sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
            }
        }

    return @($entries)
}

function Assert-LiteRtExports {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DumpbinPath,
        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $exports = Get-DllExports -DumpbinPath $DumpbinPath -LibraryPath (Join-Path $RootPath "litert_lm_c_api.dll")
    foreach ($symbol in $RequiredLiteRtExports) {
        if ($exports -notcontains $symbol) {
            throw "Missing required LiteRT export '$symbol' in litert_lm_c_api.dll"
        }
    }
}

function Assert-DependentsInBundle {
    param(
        [Parameter(Mandatory = $true)]
        [string]$DumpbinPath,
        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    foreach ($dll in Get-ChildItem -Path $RootPath -File -Filter "*.dll" | Sort-Object Name) {
        foreach ($dependent in Get-DllDependents -DumpbinPath $DumpbinPath -LibraryPath $dll.FullName) {
            if (Test-IsSystemDllName -Name $dependent) {
                continue
            }
            if (-not (Test-Path (Join-Path $RootPath $dependent))) {
                throw "Non-system dependency '$dependent' referenced by '$($dll.Name)' is missing from $RootPath"
            }
        }
    }
}

function Write-ManifestFiles {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath,
        [Parameter(Mandatory = $true)]
        [object[]]$Entries
    )

    $manifest = [pscustomobject]@{
        sourceTag = "v0.11.0"
        runtimeVariant = "cpu"
        files = @($Entries)
    }

    $manifestPath = Join-Path $RootPath "manifest.json"
    $runtimeFilesPath = Join-Path $RootPath "runtime-files.txt"

    $manifest |
        ConvertTo-Json -Depth 6 |
        Set-Content -Path $manifestPath -Encoding utf8

    @(
        $Entries | ForEach-Object { $_.name }
        "manifest.json"
    ) |
        Sort-Object |
        Set-Content -Path $runtimeFilesPath -Encoding utf8
}

function Assert-ExistingPackageManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath,
        [Parameter(Mandatory = $true)]
        [object[]]$Entries
    )

    $manifestPath = Join-Path $RootPath "manifest.json"
    $runtimeFilesPath = Join-Path $RootPath "runtime-files.txt"
    if (-not (Test-Path $manifestPath)) {
        throw "Existing packaged manifest was not found: $manifestPath"
    }
    if (-not (Test-Path $runtimeFilesPath)) {
        throw "Existing packaged runtime-files list was not found: $runtimeFilesPath"
    }

    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ($manifest.runtimeVariant -ne "cpu") {
        throw "Packaged runtime manifest runtimeVariant must be 'cpu'."
    }
    if ($manifest.sourceTag -ne "v0.11.0") {
        throw "Packaged runtime manifest sourceTag must be 'v0.11.0'."
    }

    $runtimeFiles = Get-Content -LiteralPath $runtimeFilesPath
    foreach ($entry in $runtimeFiles) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            continue
        }
        if ($entry.Contains("\") -or $entry.Contains("/") -or [System.IO.Path]::IsPathRooted($entry)) {
            throw "runtime-files.txt must contain relative file names only. Found: $entry"
        }
        if (-not (Test-Path (Join-Path $RootPath $entry))) {
            throw "Packaged runtime-files entry is missing: $entry"
        }
    }

    $expectedByName = @{}
    foreach ($entry in $Entries) {
        $expectedByName[$entry.name] = $entry
    }

    foreach ($file in $manifest.files) {
        $expected = $expectedByName[$file.name]
        if ($null -eq $expected) {
            throw "Packaged manifest.json contains unexpected file '$($file.name)'."
        }
        if ([int64]$file.size -ne [int64]$expected.size) {
            throw "Packaged manifest.json size mismatch for '$($file.name)'."
        }
        if ($file.sha256.ToString().ToLowerInvariant() -ne $expected.sha256) {
            throw "Packaged manifest.json SHA-256 mismatch for '$($file.name)'."
        }
    }
}

$targetRoot = Get-TargetBundleRoot
Assert-NoForbiddenFiles -RootPath $targetRoot
Assert-RequiredFiles -RootPath $targetRoot

$dumpbinPath = Resolve-DumpbinPath
Assert-LiteRtExports -DumpbinPath $dumpbinPath -RootPath $targetRoot
Assert-DependentsInBundle -DumpbinPath $dumpbinPath -RootPath $targetRoot

$entries = Get-ManifestEntries -RootPath $targetRoot
if ($PSCmdlet.ParameterSetName -eq "Package") {
    Assert-ExistingPackageManifest -RootPath $targetRoot -Entries $entries
} else {
    Write-ManifestFiles -RootPath $targetRoot -Entries $entries
}

Write-Host "Windows LiteRT runtime bundle verification completed."
