param(
    [string[]]$Abi = @("arm64-v8a", "x86_64")
)

$ErrorActionPreference = "Stop"
$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Resolve-Path (Join-Path $ScriptRoot "..\..")
$ContractPath = Join-Path $ScriptRoot "runtime_contract.json"
$ManifestPath = Join-Path $ProjectRoot "android\app\src\main\jniLibs\native_runtime_manifest.json"
$ReadElfPath = "C:\NoteAppProject\tools\android-sdk\ndk\28.2.13676358\toolchains\llvm\prebuilt\windows-x86_64\bin\llvm-readelf.exe"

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

function Get-NativeRuntimeManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ManifestPath
    )

    if (-not (Test-Path $ManifestPath)) {
        throw "Native runtime manifest file was not found: $ManifestPath"
    }

    return Get-Content $ManifestPath -Raw | ConvertFrom-Json
}

function Get-LibraryManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    if (-not (Test-Path $RootPath)) {
        throw "Missing library directory: $RootPath"
    }

    $manifest = @{}
    $allLibraries = Get-ChildItem -Path $RootPath -Recurse -File -Filter "*.so" |
        Group-Object Name

    foreach ($libraryGroup in $allLibraries) {
        $entries = foreach ($file in $libraryGroup.Group) {
            [pscustomobject]@{
                Name = $file.Name
                Length = $file.Length
                Hash = (Get-FileHash -Algorithm SHA256 -Path $file.FullName).Hash.ToLowerInvariant()
                FullName = $file.FullName
            }
        }

        $distinctVariants = @(
            $entries | Group-Object { "$($_.Length)|$($_.Hash)" }
        )

        if ($distinctVariants.Count -gt 1) {
            throw "Duplicate library name '$($libraryGroup.Name)' under $RootPath does not resolve to one byte-identical artifact."
        }

        $canonical = $entries |
            Sort-Object FullName |
            Select-Object -First 1

        $manifest[$libraryGroup.Name] = $canonical
    }

    return $manifest
}

function Merge-LibraryManifests {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable[]]$Manifests
    )

    $merged = @{}
    foreach ($manifest in $Manifests) {
        foreach ($entry in $manifest.GetEnumerator()) {
            $merged[$entry.Key] = $entry.Value
        }
    }

    return $merged
}

function Compare-LibraryManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$AbiName,
        [Parameter(Mandatory = $true)]
        [hashtable]$BuildManifest,
        [Parameter(Mandatory = $true)]
        [hashtable]$PackagedManifest
    )

    $allNames = @($BuildManifest.Keys + $PackagedManifest.Keys | Sort-Object -Unique)
    $results = foreach ($name in $allNames) {
        $build = $BuildManifest[$name]
        $packaged = $PackagedManifest[$name]
        $status = if ($null -eq $build) {
            "extra_in_jnilibs"
        } elseif ($null -eq $packaged) {
            "missing_in_jnilibs"
        } elseif ($build.Length -ne $packaged.Length) {
            "size_mismatch"
        } elseif ($build.Hash -ne $packaged.Hash) {
            "hash_mismatch"
        } else {
            "match"
        }

        [pscustomobject]@{
            Abi = $AbiName
            Library = $name
            Status = $status
            BuildSize = if ($build) { $build.Length } else { $null }
            PackagedSize = if ($packaged) { $packaged.Length } else { $null }
            BuildPath = if ($build) { $build.FullName } else { $null }
            PackagedPath = if ($packaged) { $packaged.FullName } else { $null }
        }
    }

    return $results
}

function Convert-ManifestLibrariesToLookup {
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$Libraries,
        [Parameter(Mandatory = $true)]
        [string]$AbiName
    )

    $lookup = @{}
    foreach ($library in $Libraries) {
        $lookup[$library.name] = [pscustomobject]@{
            Abi = $AbiName
            Name = $library.name
            Length = [int64]$library.size
            Hash = $library.sha256.ToString().ToLowerInvariant()
            FullName = $library.name
        }
    }
    return $lookup
}

function Invoke-ReadElf {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    if (-not (Test-Path $ReadElfPath)) {
        throw "llvm-readelf was not found: $ReadElfPath"
    }

    $quotedArguments = @($Arguments + $LibraryPath) | ForEach-Object {
        if ($_ -match '[\s"]') {
            '"' + $_.Replace('"', '\"') + '"'
        } else {
            $_
        }
    }

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $ReadElfPath
    $startInfo.Arguments = $quotedArguments -join ' '
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $startInfo
    try {
        if (-not $process.Start()) {
            throw "llvm-readelf did not start for $LibraryPath"
        }
        $standardOutput = $process.StandardOutput.ReadToEnd()
        $standardError = $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        if ($process.ExitCode -ne 0) {
            throw "llvm-readelf failed for $LibraryPath (exit $($process.ExitCode)): $standardError"
        }
        return @($standardOutput -split "`r?`n")
    }
    finally {
        $process.Dispose()
    }
}

function Get-DynamicNeededEntries {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    $output = Invoke-ReadElf -Arguments @("-d") -LibraryPath $LibraryPath

    $entries = @()
    foreach ($line in $output) {
        if ($line -match 'Shared library: \[(.+)\]') {
            $entries += $Matches[1]
        }
    }
    return @($entries)
}

function Get-UndefinedDynamicSymbols {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    $output = Invoke-ReadElf -Arguments @("-Ws") -LibraryPath $LibraryPath

    $symbols = New-Object System.Collections.Generic.HashSet[string]
    foreach ($line in $output) {
        if ($line -match '\bUND\b\s+([A-Za-z0-9_@.$]+)$') {
            [void]$symbols.Add($Matches[1])
        }
    }
    return @($symbols)
}

function Test-IsPlainSoname {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Entry
    )

    if ($Entry.Contains("/") -or $Entry.Contains("\")) {
        return $false
    }
    if ($Entry -match '^[A-Za-z]:') {
        return $false
    }
    return $true
}

function Test-IsKnownSystemSoname {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Entry
    )

    $knownSystemLibraries = @(
        "ld-android.so",
        "libaaudio.so",
        "libandroid.so",
        "libc.so",
        "libdl.so",
        "libEGL.so",
        "libgcc.so",
        "libGLESv2.so",
        "libGLESv3.so",
        "libjnigraphics.so",
        "liblog.so",
        "libm.so",
        "libmediandk.so",
        "libnativewindow.so",
        "libneuralnetworks.so",
        "libOpenCL.so",
        "libvulkan.so",
        "libz.so"
    )

    return $knownSystemLibraries -contains $Entry
}

function Assert-IsElfLibrary {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    if (-not (Test-Path $LibraryPath)) {
        throw "Missing native library: $LibraryPath"
    }

    $file = Get-Item $LibraryPath
    if ($file.Length -lt 1024) {
        throw "Native library is suspiciously small: $LibraryPath ($($file.Length) bytes). Did git lfs pull run?"
    }

    $stream = [System.IO.File]::OpenRead($LibraryPath)
    try {
        $bytes = New-Object byte[] 4
        $read = $stream.Read($bytes, 0, 4)
        if ($read -ne 4 -or
            $bytes[0] -ne 0x7F -or
            $bytes[1] -ne 0x45 -or
            $bytes[2] -ne 0x4C -or
            $bytes[3] -ne 0x46) {
            throw "Native library is not an ELF binary: $LibraryPath. It may be a Git LFS pointer."
        }
    }
    finally {
        $stream.Dispose()
    }
}

function Get-MinimumElfLoadAlignment {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    $output = Invoke-ReadElf -Arguments @("-lW") -LibraryPath $LibraryPath

    $alignments = foreach ($line in $output) {
        if ($line -match '^\s*LOAD\s+.*\s+(0x[0-9A-Fa-f]+)\s*$') {
            [Convert]::ToInt64($Matches[1].Substring(2), 16)
        }
    }
    if (@($alignments).Count -eq 0) {
        throw "ELF library has no LOAD segments: $LibraryPath"
    }
    return ($alignments | Measure-Object -Minimum).Minimum
}

$contract = Get-NativeRuntimeContract -ContractPath $ContractPath
$manifest = Get-NativeRuntimeManifest -ManifestPath $ManifestPath

if ($manifest.nativeBuildStamp -ne $contract.nativeBuildStamp) {
    throw "Manifest nativeBuildStamp '$($manifest.nativeBuildStamp)' does not match runtime contract '$($contract.nativeBuildStamp)'."
}
if ($manifest.runtimeCompatibilityVersion -ne $contract.runtimeCompatibilityVersion) {
    throw "Manifest runtimeCompatibilityVersion '$($manifest.runtimeCompatibilityVersion)' does not match runtime contract '$($contract.runtimeCompatibilityVersion)'."
}

$overallFailures = @()

foreach ($abiName in $Abi) {
    $buildDir = Join-Path $ScriptRoot "build-android-$abiName"
    $expectedPackagedRuntimeDir = Join-Path $buildDir "expected-packaged-runtime-libs"
    $jniLibsDir = Join-Path $ProjectRoot "android\app\src\main\jniLibs\$abiName"

    Write-Host ""
    Write-Host "Verifying native Android libraries for $abiName..."
    Write-Host "  Build dir : $buildDir"
    Write-Host "  jniLibs   : $jniLibsDir"

    $buildManifest = Get-LibraryManifest -RootPath $buildDir
    if (Test-Path $expectedPackagedRuntimeDir) {
        $buildManifest = Merge-LibraryManifests @(
            $buildManifest,
            (Get-LibraryManifest -RootPath $expectedPackagedRuntimeDir)
        )
    }
    $packagedManifest = Get-LibraryManifest -RootPath $jniLibsDir
    $manifestAbi = $manifest.abis.$abiName
    if ($null -eq $manifestAbi) {
        throw "Manifest does not contain ABI entry: $abiName"
    }
    $manifestLiteRtEnabled = $false
    if ($null -ne $manifestAbi.PSObject.Properties['litertLmEnabled']) {
        $manifestLiteRtEnabled = [bool]$manifestAbi.litertLmEnabled
    }
    if ($manifestLiteRtEnabled -and $abiName -ne "arm64-v8a") {
        throw "Manifest claims LiteRT-LM is enabled for unsupported ABI: $abiName"
    }
    $packagedHasLiteRtLm = $packagedManifest.ContainsKey("liblitert_lm_c_api.so")
    if ($manifestLiteRtEnabled -and -not $packagedHasLiteRtLm) {
        throw "Manifest claims LiteRT-LM is enabled for $abiName, but liblitert_lm_c_api.so is missing from packaged jniLibs."
    }
    if (-not $manifestLiteRtEnabled -and $packagedHasLiteRtLm) {
        throw "Packaged jniLibs for $abiName include liblitert_lm_c_api.so, but the manifest does not mark LiteRT-LM as enabled."
    }
    Write-Host "  LiteRT-LM : $manifestLiteRtEnabled"
    $manifestLookup = Convert-ManifestLibrariesToLookup -Libraries @($manifestAbi.libraries) -AbiName $abiName

    $results = Compare-LibraryManifest `
        -AbiName $abiName `
        -BuildManifest $buildManifest `
        -PackagedManifest $packagedManifest
    $manifestResults = Compare-LibraryManifest `
        -AbiName $abiName `
        -BuildManifest $packagedManifest `
        -PackagedManifest $manifestLookup

    $results |
        Sort-Object Library |
        Format-Table Abi, Library, Status, BuildSize, PackagedSize -AutoSize

    Write-Host "  Manifest check:"
    $manifestResults |
        Sort-Object Library |
        Format-Table Abi, Library, Status, BuildSize, PackagedSize -AutoSize

    $failures = $results | Where-Object { $_.Status -ne "match" }
    $manifestFailures = $manifestResults | Where-Object { $_.Status -ne "match" }
    if ($failures) {
        $overallFailures += $failures
    }
    if ($manifestFailures) {
        $overallFailures += $manifestFailures
    }

    foreach ($library in $packagedManifest.Values) {
        Assert-IsElfLibrary -LibraryPath $library.FullName
        if ($abiName -eq "arm64-v8a") {
            $minimumLoadAlignment = Get-MinimumElfLoadAlignment -LibraryPath $library.FullName
            if ($minimumLoadAlignment -lt 0x4000) {
                $overallFailures += [pscustomobject]@{
                    Abi = $abiName
                    Library = $library.Name
                    Status = "elf_load_alignment_below_16kb"
                    BuildPath = "minimum_alignment=0x$($minimumLoadAlignment.ToString('x'))"
                    PackagedPath = $library.FullName
                }
            }
        }
        foreach ($neededEntry in Get-DynamicNeededEntries -LibraryPath $library.FullName) {
            if (-not (Test-IsPlainSoname -Entry $neededEntry)) {
                $overallFailures += [pscustomobject]@{
                    Abi = $abiName
                    Library = $library.Name
                    Status = "invalid_needed_entry"
                    BuildPath = $neededEntry
                    PackagedPath = $library.FullName
                }
                continue
            }

            if (Test-IsKnownSystemSoname -Entry $neededEntry) {
                continue
            }

            if (-not $packagedManifest.ContainsKey($neededEntry)) {
                $overallFailures += [pscustomobject]@{
                    Abi = $abiName
                    Library = $library.Name
                    Status = "missing_needed_dependency"
                    BuildPath = $neededEntry
                    PackagedPath = $library.FullName
                }
            }
        }
    }

    if ($packagedManifest.ContainsKey("libmindflow_ai.so")) {
        $mindflowLibrary = $packagedManifest["libmindflow_ai.so"]
        $mindflowNeededEntries = Get-DynamicNeededEntries -LibraryPath $mindflowLibrary.FullName
        if ($mindflowNeededEntries -contains "liblitert_lm_c_api.so") {
            $overallFailures += [pscustomobject]@{
                Abi = $abiName
                Library = "libmindflow_ai.so"
                Status = "litert_hard_linked"
                BuildPath = "liblitert_lm_c_api.so"
                PackagedPath = $mindflowLibrary.FullName
            }
        }

        $mindflowUndefinedSymbols = Get-UndefinedDynamicSymbols -LibraryPath $mindflowLibrary.FullName
        foreach ($symbol in $mindflowUndefinedSymbols | Where-Object { $_ -like "litert_lm_*" }) {
            $overallFailures += [pscustomobject]@{
                Abi = $abiName
                Library = "libmindflow_ai.so"
                Status = "litert_symbol_import"
                BuildPath = $symbol
                PackagedPath = $mindflowLibrary.FullName
            }
        }
    }

    if ($packagedHasLiteRtLm) {
        $liteRtLibrary = $packagedManifest["liblitert_lm_c_api.so"]
        $liteRtUndefinedSymbols = Get-UndefinedDynamicSymbols -LibraryPath $liteRtLibrary.FullName
        if ($liteRtUndefinedSymbols | Where-Object { $_ -like "_Unwind_Resume*" }) {
            $overallFailures += [pscustomobject]@{
                Abi = $abiName
                Library = "liblitert_lm_c_api.so"
                Status = "unresolved_unwind_symbol"
                BuildPath = "_Unwind_Resume"
                PackagedPath = $liteRtLibrary.FullName
            }
        }
    }
}

if ($overallFailures.Count -gt 0) {
    Write-Host ""
    Write-Host "Native Android packaging verification failed." -ForegroundColor Red
    $overallFailures |
        Sort-Object Abi, Library |
        Format-Table Abi, Library, Status, BuildPath, PackagedPath -AutoSize
    exit 1
}

Write-Host ""
Write-Host "Native Android packaging verification passed." -ForegroundColor Green
