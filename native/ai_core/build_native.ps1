param (
    [string]$ABI = "arm64-v8a",
    [switch]$Incremental,
    [switch]$EnableLiteRtLm,
    [switch]$BuildLiteRtLmCoreOnly,
    [switch]$DisableHexagon,
    [string]$LiteRtLmRoot = "",
    [string]$NativeBuildStamp = "",
    [string]$RuntimeCompatibilityVersion = ""
)

$ErrorActionPreference = "Stop"
$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$OriginalLocation = Get-Location
$OriginalPath = $env:PATH
$OriginalInclude = $env:INCLUDE
$OriginalLib = $env:LIB
$OriginalLibPath = $env:LIBPATH
$OriginalAndroidNdkRoot = $env:ANDROID_NDK_ROOT
$OriginalAndroidNdkHome = $env:ANDROID_NDK_HOME
$OriginalAndroidNdk = $env:ANDROID_NDK

$NDK_PATH = "C:\NoteAppProject\tools\android-sdk\ndk\28.2.13676358"
$CMAKE_PATH = "C:\Users\Ali\AppData\Local\Android\Sdk\cmake\4.1.2\bin\cmake.exe"
$NINJA_PATH = "C:\Users\Ali\AppData\Local\Android\Sdk\cmake\4.1.2\bin\ninja.exe"
$GLSLC_PATH = Join-Path $NDK_PATH "shader-tools\windows-x86_64\glslc.exe"
$TOOLCHAIN_BIN = Join-Path $NDK_PATH "toolchains\llvm\prebuilt\windows-x86_64\bin"
$SHADER_TOOLS_BIN = Join-Path $NDK_PATH "shader-tools\windows-x86_64"
$DefaultVulkanIncludeDir = Join-Path $NDK_PATH "toolchains\llvm\prebuilt\windows-x86_64\sysroot\usr\include"
$VulkanSdkRoot = $env:VULKAN_SDK
$DetectedVulkanSdkRoot = $null
if ([string]::IsNullOrWhiteSpace($VulkanSdkRoot) -and (Test-Path "C:\VulkanSDK")) {
    $DetectedVulkanSdkRoot = Get-ChildItem "C:\VulkanSDK" -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        Select-Object -First 1 -ExpandProperty FullName
    if (-not [string]::IsNullOrWhiteSpace($DetectedVulkanSdkRoot)) {
        $VulkanSdkRoot = $DetectedVulkanSdkRoot
    }
}
$UserVulkanIncludeDir = $env:VULKAN_HPP_INCLUDE_DIR
$VULKAN_INCLUDE_DIR = if (-not [string]::IsNullOrWhiteSpace($UserVulkanIncludeDir)) {
    $UserVulkanIncludeDir
} elseif (-not [string]::IsNullOrWhiteSpace($VulkanSdkRoot) -and (Test-Path (Join-Path $VulkanSdkRoot "Include"))) {
    Join-Path $VulkanSdkRoot "Include"
} else {
    $DefaultVulkanIncludeDir
}
$VULKAN_HPP_HEADER = Join-Path $VULKAN_INCLUDE_DIR "vulkan\vulkan.hpp"
$SCAN_DEPS_PATH = Join-Path $TOOLCHAIN_BIN "clang-scan-deps.exe"
$LLVM_AR_PATH = Join-Path $TOOLCHAIN_BIN "llvm-ar.exe"
$LLVM_RANLIB_PATH = Join-Path $TOOLCHAIN_BIN "llvm-ranlib.exe"
$LLVM_NM_PATH = Join-Path $TOOLCHAIN_BIN "llvm-nm.exe"
$LLVM_READELF_PATH = Join-Path $TOOLCHAIN_BIN "llvm-readelf.exe"
$LLVM_OBJCOPY_PATH = Join-Path $TOOLCHAIN_BIN "llvm-objcopy.exe"
$LLVM_STRIP_PATH = Join-Path $TOOLCHAIN_BIN "llvm-strip.exe"
$VS_DEV_CMD = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\Tools\VsDevCmd.bat"

$BUILD_DIR = Join-Path $ScriptRoot "build-android-$ABI"
$JNILIBS_DIR = Join-Path $ScriptRoot "..\..\android\app\src\main\jniLibs\$ABI"
$STAGING_JNILIBS_DIR = "${JNILIBS_DIR}.__new"
$BACKUP_JNILIBS_DIR = "${JNILIBS_DIR}.__backup"
$RequiredLibraries = @(
    "libmindflow_ai.so",
    "libllama.so",
    "libggml.so",
    "libggml-cpu.so",
    "libggml-base.so"
)
$PreferredToolPaths = @(
    (Join-Path $env:USERPROFILE ".cargo\bin"),
    $TOOLCHAIN_BIN,
    $SHADER_TOOLS_BIN,
    (Split-Path $CMAKE_PATH),
    (Split-Path $NINJA_PATH),
    (Join-Path $env:WINDIR "System32"),
    $env:WINDIR
)

$env:ANDROID_NDK_ROOT = $NDK_PATH
$env:ANDROID_NDK_HOME = $NDK_PATH
$env:ANDROID_NDK = $NDK_PATH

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

function Get-LiteRtLmPackageConfiguration {
    param(
        [Parameter(Mandatory = $true)]
        [object]$RuntimeContract,
        [Parameter(Mandatory = $true)]
        [string]$ScriptRoot,
        [Parameter(Mandatory = $true)]
        [string]$Abi,
        [Parameter(Mandatory = $true)]
        [bool]$Enabled,
        [string]$ConfiguredRoot
    )

    $packaging = $RuntimeContract.optionalRuntimePackaging.litertLm
    $supportedAbi = if ($null -ne $packaging -and -not [string]::IsNullOrWhiteSpace($packaging.firstSupportedAbi)) {
        $packaging.firstSupportedAbi
    } else {
        "arm64-v8a"
    }
    $vendorRootRelative = if ($null -ne $packaging -and -not [string]::IsNullOrWhiteSpace($packaging.vendorRoot)) {
        $packaging.vendorRoot
    } else {
        "third_party/litert_lm"
    }
    $androidPrebuiltSubdir = if ($null -ne $packaging -and -not [string]::IsNullOrWhiteSpace($packaging.androidPrebuiltSubdir)) {
        $packaging.androidPrebuiltSubdir
    } else {
        "prebuilt/android"
    }
    $requiredLibraries = if ($null -ne $packaging -and $null -ne $packaging.requiredLibraries) {
        @($packaging.requiredLibraries)
    } else {
        @("liblitert_lm_c_api.so")
    }

    $resolvedRoot = if (-not [string]::IsNullOrWhiteSpace($ConfiguredRoot)) {
        $ConfiguredRoot
    } else {
        Join-Path $ScriptRoot ($vendorRootRelative -replace "/", "\")
    }

    if (-not $Enabled) {
        return [pscustomobject]@{
            Enabled = $false
            SupportedAbi = $supportedAbi
            Root = $resolvedRoot
            AbiDirectory = $null
            RequiredLibraries = @($requiredLibraries)
        }
    }

    if ($Abi -ne $supportedAbi) {
        throw "LiteRT-LM packaging is currently limited to ABI '$supportedAbi'. Requested ABI: $Abi"
    }
    if (-not (Test-Path $resolvedRoot)) {
        throw "LiteRT-LM vendor root was not found: $resolvedRoot"
    }

    $prebuiltRoot = Join-Path $resolvedRoot ($androidPrebuiltSubdir -replace "/", "\")
    $abiDirectory = Join-Path $prebuiltRoot $Abi
    if (-not (Test-Path $abiDirectory)) {
        throw "LiteRT-LM Android prebuilt directory was not found: $abiDirectory"
    }

    foreach ($libraryName in $requiredLibraries) {
        $libraryPath = Join-Path $abiDirectory $libraryName
        if (-not (Test-Path $libraryPath)) {
            throw "Missing required LiteRT-LM library: $libraryPath"
        }
    }

    return [pscustomobject]@{
        Enabled = $true
        SupportedAbi = $supportedAbi
        Root = $resolvedRoot
        AbiDirectory = $abiDirectory
        RequiredLibraries = @($requiredLibraries)
    }
}

function Get-LiteRtLmVendoredTag {
    param(
        [Parameter(Mandatory = $true)]
        [object]$RuntimeContract
    )

    $packaging = $RuntimeContract.optionalRuntimePackaging.litertLm
    if ($null -ne $packaging -and -not [string]::IsNullOrWhiteSpace($packaging.vendoredLiteRtLmTag)) {
        return $packaging.vendoredLiteRtLmTag
    }
    return "unknown"
}

function Get-LiteRtLmUpstreamAndroidPrebuiltDir {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Root,
        [Parameter(Mandatory = $true)]
        [string]$Abi
    )

    switch ($Abi) {
        "arm64-v8a" { return (Join-Path $Root "prebuilt\android_arm64") }
        "x86_64" { return (Join-Path $Root "prebuilt\android_x86_64") }
        default { return $null }
    }
}

function Find-LatestVersionDirectory {
    param(
        [string]$ParentDir
    )

    if ([string]::IsNullOrWhiteSpace($ParentDir) -or -not (Test-Path $ParentDir)) {
        return $null
    }

    return Get-ChildItem -Path $ParentDir -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}

function Resolve-HexagonSdkRoot {
    param(
        [string]$ConfiguredRoot
    )

    if (-not [string]::IsNullOrWhiteSpace($ConfiguredRoot) -and (Test-Path $ConfiguredRoot)) {
        return $ConfiguredRoot
    }

    $defaultParent = "C:\Qualcomm\Hexagon_SDK"
    return Find-LatestVersionDirectory -ParentDir $defaultParent
}

function Resolve-HexagonToolsRoot {
    param(
        [string]$SdkRoot,
        [string]$ConfiguredRoot
    )

    if (-not [string]::IsNullOrWhiteSpace($ConfiguredRoot) -and (Test-Path $ConfiguredRoot)) {
        return $ConfiguredRoot
    }

    if ([string]::IsNullOrWhiteSpace($SdkRoot) -or -not (Test-Path $SdkRoot)) {
        return $null
    }

    $sdkConfigPath = Join-Path $SdkRoot "hexagon_sdk.json"
    if (Test-Path $sdkConfigPath) {
        try {
            $sdkConfig = Get-Content $sdkConfigPath -Raw | ConvertFrom-Json
            $relativeToolsPath = $sdkConfig.root.tools.info[0].path
            if (-not [string]::IsNullOrWhiteSpace($relativeToolsPath)) {
                $resolvedFromJson = Join-Path $SdkRoot $relativeToolsPath
                if (Test-Path $resolvedFromJson) {
                    return $resolvedFromJson
                }
            }
        } catch {
            Write-Host "Warning: failed to parse $sdkConfigPath for HEXAGON_TOOLS_ROOT auto-detection."
        }
    }

    $defaultToolsParent = Join-Path $SdkRoot "tools\HEXAGON_Tools"
    return Find-LatestVersionDirectory -ParentDir $defaultToolsParent
}

function Import-CmdEnvironment {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BatchFile,
        [string]$Arguments = ""
    )

    if (-not (Test-Path $BatchFile)) {
        throw "Batch file not found: $BatchFile"
    }

    $command = "`"$BatchFile`" $Arguments >nul && set"
    $envLines = & cmd.exe /s /c $command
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
        Set-Item -Path "Env:$name" -Value $value
    }
}

function Restore-OptionalEnvVar {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [string]$Value
    )

    if ($null -eq $Value) {
        Remove-Item -Path "Env:$Name" -ErrorAction SilentlyContinue
    } else {
        Set-Item -Path "Env:$Name" -Value $Value
    }
}

function Ensure-LiteRtLmCompatibilityLayout {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Root,
        [Parameter(Mandatory = $true)]
        [string]$Abi
    )

    $compatDir = Join-Path $Root "prebuilt\android\$Abi"
    New-Item -ItemType Directory -Force -Path $compatDir | Out-Null

    $upstreamAbiDir = Get-LiteRtLmUpstreamAndroidPrebuiltDir -Root $Root -Abi $Abi
    if ($null -eq $upstreamAbiDir -or -not (Test-Path $upstreamAbiDir)) {
        return $compatDir
    }

    Get-ChildItem -Path $upstreamAbiDir -File -Filter "*.so" | ForEach-Object {
        $destinationPath = Join-Path $compatDir $_.Name
        try {
            Copy-Item -Path $_.FullName -Destination $destinationPath -Force
        } catch [System.IO.IOException] {
            if (-not (Test-Path $destinationPath)) {
                throw
            }
            Write-Host "Warning: could not refresh locked LiteRT-LM prebuilt $destinationPath; keeping existing file."
        }
    }

    return $compatDir
}

function Get-DynamicNeededEntries {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LibraryPath
    )

    if (-not (Test-Path $LLVM_READELF_PATH)) {
        throw "llvm-readelf was not found: $LLVM_READELF_PATH"
    }

    $output = & $LLVM_READELF_PATH -d $LibraryPath
    if ($LASTEXITCODE -ne 0) {
        throw "llvm-readelf failed for $LibraryPath"
    }

    $entries = @()
    foreach ($line in $output) {
        if ($line -match 'Shared library: \[(.+)\]') {
            $entries += $Matches[1]
        }
    }
    return @($entries)
}

function Resolve-LiteRtLmTransitiveDependencyPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BuiltLibraryPath,
        [Parameter(Mandatory = $true)]
        [string]$DependencyName
    )

    $parent = Split-Path -Parent $BuiltLibraryPath
    for ($i = 0; $i -lt 4 -and -not [string]::IsNullOrWhiteSpace($parent); $i++) {
        $parent = Split-Path -Parent $parent
    }

    if ([string]::IsNullOrWhiteSpace($parent) -or -not (Test-Path $parent)) {
        $parent = $null
    }

    $candidate = $null
    if (-not [string]::IsNullOrWhiteSpace($parent)) {
        $candidate = Get-ChildItem -Path $parent -Recurse -File -Filter $DependencyName -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty FullName
    }
    if (-not [string]::IsNullOrWhiteSpace($candidate)) {
        return $candidate
    }

    return Get-ChildItem -Path $ScriptRoot -Recurse -File -Filter $DependencyName -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -like "*litert_lm*" } |
        Select-Object -First 1 -ExpandProperty FullName
}

function Sync-LiteRtLmTransitiveDependencies {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BuiltLibraryPath,
        [Parameter(Mandatory = $true)]
        [string]$CompatDir
    )

    foreach ($neededEntry in Get-DynamicNeededEntries -LibraryPath $BuiltLibraryPath) {
        if ($neededEntry -ne "libkissfft-float.so") {
            continue
        }

        $destinationPath = Join-Path $CompatDir $neededEntry
        if (Test-Path $destinationPath) {
            continue
        }

        $sourcePath = Resolve-LiteRtLmTransitiveDependencyPath `
            -BuiltLibraryPath $BuiltLibraryPath `
            -DependencyName $neededEntry
        if ([string]::IsNullOrWhiteSpace($sourcePath) -or -not (Test-Path $sourcePath)) {
            throw "Failed to locate required LiteRT-LM transitive dependency '$neededEntry' for $BuiltLibraryPath"
        }

        Copy-Item -Path $sourcePath -Destination $destinationPath -Force
    }
}

function Ensure-DirectoryForFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $parent = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
}

function Ensure-ZipToolExtracted {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [Parameter(Mandatory = $true)]
        [string]$DownloadUrl,
        [Parameter(Mandatory = $true)]
        [string]$DestinationDir,
        [Parameter(Mandatory = $true)]
        [string]$ExpectedExecutable
    )

    if (Test-Path $ExpectedExecutable) {
        return $ExpectedExecutable
    }

    $downloadDir = Join-Path $ScriptRoot "_downloads\litertlm-host-tools"
    New-Item -ItemType Directory -Force -Path $downloadDir | Out-Null
    New-Item -ItemType Directory -Force -Path $DestinationDir | Out-Null

    $archiveName = Split-Path $DownloadUrl -Leaf
    $archivePath = Join-Path $downloadDir $archiveName

    if (-not (Test-Path $archivePath)) {
        Write-Host "Downloading $Name host tool from $DownloadUrl..."
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $archivePath
    }

    $extractRoot = Join-Path $DestinationDir "__extract"
    if (Test-Path $extractRoot) {
        Remove-DirectoryRobustly -Path $extractRoot
    }
    New-Item -ItemType Directory -Force -Path $extractRoot | Out-Null
    Expand-Archive -Path $archivePath -DestinationPath $extractRoot -Force

    $candidate = Get-ChildItem -Path $extractRoot -Recurse -File |
        Where-Object { $_.Name -ieq (Split-Path $ExpectedExecutable -Leaf) } |
        Select-Object -First 1
    if ($null -eq $candidate) {
        throw "Downloaded $Name archive did not contain $(Split-Path $ExpectedExecutable -Leaf)"
    }

    Ensure-DirectoryForFile -Path $ExpectedExecutable
    Copy-Item -Path $candidate.FullName -Destination $ExpectedExecutable -Force
    return $ExpectedExecutable
}

function Ensure-LiteRtLmHostGenerationTools {
    $toolsRoot = Join-Path $ScriptRoot "_litertlm-host-tools"
    $protocDir = Join-Path $toolsRoot "protobuf-31.1\bin"
    $flatcDir = Join-Path $toolsRoot "flatbuffers-25.9.23\bin"
    $protocExe = Join-Path $protocDir "protoc.exe"
    $flatcExe = Join-Path $flatcDir "flatc.exe"

    Ensure-ZipToolExtracted `
        -Name "protoc" `
        -DownloadUrl "https://github.com/protocolbuffers/protobuf/releases/download/v31.1/protoc-31.1-win64.zip" `
        -DestinationDir $protocDir `
        -ExpectedExecutable $protocExe | Out-Null

    Ensure-ZipToolExtracted `
        -Name "flatc" `
        -DownloadUrl "https://github.com/google/flatbuffers/releases/download/v25.9.23/Windows.flatc.binary.zip" `
        -DestinationDir $flatcDir `
        -ExpectedExecutable $flatcExe | Out-Null

    return [pscustomobject]@{
        Protoc = $protocExe
        ProtocBinDir = $protocDir
        Flatc = $flatcExe
        FlatcBinDir = $flatcDir
    }
}

function Repair-LiteRtLmCargoAndroidToolchainBindings {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BuildDir,
        [Parameter(Mandatory = $true)]
        [string]$AndroidTriple,
        [Parameter(Mandatory = $true)]
        [string]$CargoLinkerWrapper,
        [Parameter(Mandatory = $true)]
        [string]$CcWrapper,
        [Parameter(Mandatory = $true)]
        [string]$CxxWrapper,
        [Parameter(Mandatory = $true)]
        [string]$ArPath
    )

    $buildNinjaPath = Join-Path $BuildDir "build.ninja"
    if (-not (Test-Path $buildNinjaPath)) {
        throw "LiteRT-LM build.ninja was not found: $buildNinjaPath"
    }

    $androidTriplePattern = [regex]::Escape($AndroidTriple)
    $cargoEnvName = "CARGO_TARGET_$($AndroidTriple.Replace('-', '_').ToUpperInvariant())_LINKER"
    $cargoEnvPattern = [regex]::Escape($cargoEnvName)
    $updatedContent = Get-Content -Path $buildNinjaPath -Raw
    $updatedContent = [regex]::Replace(
        $updatedContent,
        "${cargoEnvPattern}=[^ `r`n`"]+",
        "${cargoEnvName}=$CargoLinkerWrapper"
    )
    $updatedContent = [regex]::Replace(
        $updatedContent,
        "CC_${androidTriplePattern}=[^ `r`n`"]+",
        "CC_${AndroidTriple}=$CcWrapper"
    )
    $updatedContent = [regex]::Replace(
        $updatedContent,
        "CXX_${androidTriplePattern}=[^ `r`n`"]+",
        "CXX_${AndroidTriple}=$CxxWrapper"
    )
    $updatedContent = [regex]::Replace(
        $updatedContent,
        "AR_${androidTriplePattern}=[^ `r`n`"]+",
        "AR_${AndroidTriple}=$ArPath"
    )

    if ($updatedContent -notmatch "CC_${androidTriplePattern}=") {
        $underscoreTriple = $AndroidTriple.Replace('-', '_')
        $cargoToolchainEnvironment = @(
            "CC_${AndroidTriple}=$CcWrapper",
            "CC_${underscoreTriple}=$CcWrapper",
            "CXX_${AndroidTriple}=$CxxWrapper",
            "CXX_${underscoreTriple}=$CxxWrapper",
            "AR_${AndroidTriple}=$ArPath",
            "AR_${underscoreTriple}=$ArPath"
        ) -join " "
        $updatedContent = $updatedContent.Replace(
            "cmake.exe -E env $cargoEnvName=",
            "cmake.exe -E env $cargoToolchainEnvironment $cargoEnvName="
        )
    }

    Set-Content -Path $buildNinjaPath -Value $updatedContent -NoNewline
}

function Repair-LiteRtLmCorrosionAndroidToolchainBindings {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BuildDir
    )

    $corrosionCmakePath = Join-Path $BuildDir "third_party\corrosion\cmake\Corrosion.cmake"
    if (-not (Test-Path $corrosionCmakePath)) {
        throw "LiteRT-LM Corrosion.cmake was not found: $corrosionCmakePath"
    }

    $originalContent = Get-Content -Path $corrosionCmakePath -Raw
    $patchedContent = $originalContent

    $corrosionBlockPattern = '(?ms)^(\s*)if\(CMAKE_C_COMPILER\)\r?\n.*?^\1endif\(\)\r?\n\1if\(CMAKE_CXX_COMPILER\)\r?\n.*?^\1endif\(\)\r?\n\1# cc-rs doesn''t seem to support `llvm-ar` \(commandline syntax\), wo we might as well just use\r?\n\1# the default AR\.\r?\n\1if\(CMAKE_AR AND NOT \(Rust_CARGO_TARGET_ENV STREQUAL "msvc"\)\)\r?\n.*?^\1endif\(\)'
    $corrosionBlockReplacement = @'
${indent}if(NOT ANDROID)
${indent}    if(CMAKE_C_COMPILER)
${indent}        # This variable is read by cc-rs (often used in build scripts) to determine the c-compiler.
${indent}        # It can still be overridden if the user sets the non underscore variant via the environment variables
${indent}        # on the target.
${indent}        list(APPEND corrosion_cc_rs_flags "CC_${stripped_target_triple}=${CMAKE_C_COMPILER}")
${indent}    endif()
${indent}    if(CMAKE_CXX_COMPILER)
${indent}        list(APPEND corrosion_cc_rs_flags "CXX_${stripped_target_triple}=${CMAKE_CXX_COMPILER}")
${indent}    endif()
${indent}    # cc-rs doesn't seem to support `llvm-ar` (commandline syntax), so we might as well just use
${indent}    # the default AR.
${indent}    if(CMAKE_AR AND NOT (Rust_CARGO_TARGET_ENV STREQUAL "msvc"))
${indent}        list(APPEND corrosion_cc_rs_flags "AR_${stripped_target_triple}=${CMAKE_AR}")
${indent}    endif()
${indent}endif()
'@

    $patchedContent = [regex]::Replace(
        $patchedContent,
        $corrosionBlockPattern,
        {
            param($match)
            $indent = $match.Groups[1].Value
            return $corrosionBlockReplacement.Replace('${indent}', $indent)
        },
        1
    )

    if ($patchedContent -eq $originalContent) {
        if ($originalContent -match "if\(NOT ANDROID\)\s*\r?\n\s*if\(CMAKE_C_COMPILER\)") {
            return
        }
        throw "Failed to patch Corrosion Android cc-rs tool bindings in $corrosionCmakePath"
    }

    Set-Content -Path $corrosionCmakePath -Value $patchedContent -NoNewline
}

function Sync-LiteRtLmGeneratedRuntimeSources {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot,
        [Parameter(Mandatory = $true)]
        [string]$BuildDir
    )

    $sourceToGeneratedMap = @(
        @{
            Source = "runtime\executor\llm_executor_settings_utils.cc"
            Destination = "generated\src\runtime\executor\llm_executor_settings_utils.cc"
        },
        @{
            Source = "runtime\executor\llm_litert_npu_compiled_model_executor.cc"
            Destination = "generated\src\runtime\executor\llm_litert_npu_compiled_model_executor.cc"
        },
        @{
            Source = "runtime\executor\vision_litert_compiled_model_executor.cc"
            Destination = "generated\src\runtime\executor\vision_litert_compiled_model_executor.cc"
        },
        @{
            Source = "runtime\core\engine_impl.cc"
            Destination = "generated\src\runtime\core\engine_impl.cc"
        },
        @{
            Source = "runtime\components\prompt_template.cc"
            Destination = "generated\src\runtime\components\prompt_template.cc"
        },
        @{
            Source = "runtime\components\prompt_template.h"
            Destination = "generated\src\runtime\components\prompt_template.h"
        },
        @{
            Source = "runtime\components\tool_use\fc_parser_utils.cc"
            Destination = "generated\src\runtime\components\tool_use\fc_parser_utils.cc"
        },
        @{
            Source = "runtime\components\tool_use\json_parser_utils.cc"
            Destination = "generated\src\runtime\components\tool_use\json_parser_utils.cc"
        },
        @{
            Source = "runtime\components\tool_use\parser_common.cc"
            Destination = "generated\src\runtime\components\tool_use\parser_common.cc"
        },
        @{
            Source = "runtime\components\tool_use\parser_common.h"
            Destination = "generated\src\runtime\components\tool_use\parser_common.h"
        },
        @{
            Source = "runtime\components\tool_use\parser_common_test.cc"
            Destination = "generated\src\runtime\components\tool_use\parser_common_test.cc"
        },
        @{
            Source = "runtime\components\tool_use\python_parser_utils.cc"
            Destination = "generated\src\runtime\components\tool_use\python_parser_utils.cc"
        }
    )

    foreach ($entry in $sourceToGeneratedMap) {
        $sourcePath = Join-Path $SourceRoot $entry.Source
        $destinationPath = Join-Path $BuildDir $entry.Destination

        if (-not (Test-Path $sourcePath)) {
            throw "LiteRT-LM patched source file was not found: $sourcePath"
        }
        if (-not (Test-Path $destinationPath)) {
            throw "LiteRT-LM generated mirror file was not found: $destinationPath"
        }

        Copy-Item -Path $sourcePath -Destination $destinationPath -Force

        # Corrosion/cxxbridge emits stable .h names for these Rust bridges,
        # while the v0.11.0 C++ sources still reference Bazel-style .rs.h
        # aliases. Point the generated mirrors at the headers that exist.
        $generatedContent = Get-Content -Path $destinationPath -Raw
        $generatedContent = $generatedContent.Replace(
            'runtime/components/rust/minijinja_template.rs.h',
            'runtime/components/rust/minijinja_template.h'
        )
        $generatedContent = $generatedContent.Replace(
            'runtime/components/tool_use/rust/parsers.rs.h',
            'runtime/components/tool_use/rust/parsers.h'
        )
        Set-Content -Path $destinationPath -Value $generatedContent -NoNewline
    }
}

function Ensure-LiteRtLmSharedCApiTarget {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $cApiCmakePath = Join-Path $SourceRoot "c\CMakeLists.txt"
    if (-not (Test-Path $cApiCmakePath)) {
        throw "LiteRT-LM C API CMake file was not found: $cApiCmakePath"
    }

    $originalContent = Get-Content -Path $cApiCmakePath -Raw

    $sharedTarget = @'

# MindFlow Android packaging target. Upstream v0.11.0 exposes only the static
# C engine, while the app loads a stable shared C ABI with dlopen().
add_litertlm_library(c_engine_shared SHARED
  engine.cc
)
add_library(LiteRTLM::C::EngineShared ALIAS c_engine_shared)
set_target_properties(c_engine_shared PROPERTIES OUTPUT_NAME "litert_lm_c_api")

target_include_directories(c_engine_shared
  PRIVATE
    ${LITERTLM_INCLUDE_PATHS}
    ${LITERT_INCLUDE_PATHS}
    ${THIRD_PARTY_DIR}/json/include
)

target_link_libraries(c_engine_shared
  PUBLIC
    LITERTLM_DEPS

    LiteRTLM::Runtime::Conversation
    LiteRTLM::Runtime::Conversation::IoTypes
    LiteRTLM::Runtime::Core::EngineImpl
    LiteRTLM::Runtime::Engine::Interface
    LiteRTLM::Runtime::Engine::Settings
    LiteRTLM::Runtime::Engine::IoTypes
    LiteRTLM::Runtime::Executor::ExecutorSettingsBase
)

if(ANDROID)
  target_link_options(c_engine_shared PRIVATE
    "-Wl,-z,max-page-size=16384"
    "-Wl,-z,common-page-size=16384"
  )
endif()
'@

    $updatedContent = $originalContent
    if ($updatedContent -notmatch "add_litertlm_library\(c_engine_shared\s+SHARED") {
        $updatedContent = $updatedContent.TrimEnd() + $sharedTarget + "`r`n"
    }

    if ($updatedContent -notmatch 'MindFlow Android engine registration retention') {
        $engineRegistrationRetention = @'

# MindFlow Android engine registration retention. EngineImpl owns a static
# registrar whose object file is otherwise discarded from this shared library.
if(ANDROID AND TARGET c_engine_shared)
  target_link_libraries(c_engine_shared
    PRIVATE
      "-Wl,--whole-archive"
      LiteRTLM::Runtime::Core::EngineImpl
      "-Wl,--no-whole-archive"
  )
endif()
'@
        $updatedContent = $updatedContent.TrimEnd() + $engineRegistrationRetention + "`r`n"
    }

    if ($updatedContent -ne $originalContent) {
        Set-Content -Path $cApiCmakePath -Value $updatedContent -NoNewline
    }

    $runtimeCmakePath = Join-Path $SourceRoot "cmake\packages\litert_lm\CMakeLists.txt"
    if (-not (Test-Path $runtimeCmakePath)) {
        throw "LiteRT-LM runtime CMake file was not found: $runtimeCmakePath"
    }
    $runtimeContent = Get-Content -Path $runtimeCmakePath -Raw
    if ($runtimeContent -notmatch 'MindFlow shared C API aggregate link') {
        $sharedAggregateLink = @'

# MindFlow shared C API aggregate link. The upstream static component targets
# use compile-time shims; final binaries must link the complete ODML and core
# archive payloads as one rescan group, matching litert_lm_main.
if(TARGET c_engine_shared)
  target_link_libraries(c_engine_shared
    PUBLIC
      ${_LITERTLM_LINK_MULTIDEF}
      ${_LITERTLM_LINK_GROUP_START}
      ${_LITERTLM_LINK_WHOLE_START}
      ${_LITERTLM_ODML_EXPANDED_LIST}
      ${_LITERTLM_LINK_WHOLE_END}
      ${_LITERTLM_CORE_EXPANDED_LIST}
      libpng_lib
      kissfft_lib
      miniaudio_lib
      minizip_lib
      minja_lib
      zlib_lib
      antlr_lib
      LiteRTLM::nlohmann_json::nlohmann_json
      opencl_headers_lib
      ${_LITERTLM_SYSLIBS}
      ${_LITERTLM_LINK_GROUP_END}
  )
endif()
'@
        Set-Content -Path $runtimeCmakePath -Value ($runtimeContent.TrimEnd() + $sharedAggregateLink + "`r`n") -NoNewline
    }
}

function Ensure-LiteRtLmConstrainedDecodingDependencyTarget {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $constrainedDecodingCmakePath = Join-Path $SourceRoot "runtime\components\constrained_decoding\CMakeLists.txt"
    if (-not (Test-Path $constrainedDecodingCmakePath)) {
        throw "LiteRT-LM constrained-decoding CMake file was not found: $constrainedDecodingCmakePath"
    }

    $originalContent = Get-Content -Path $constrainedDecodingCmakePath -Raw
    $correctedContent = $originalContent.Replace(
        "    LITERTLM_DEP`r`n",
        "    LITERTLM_DEPS`r`n"
    ).Replace(
        "    LITERTLM_DEP`n",
        "    LITERTLM_DEPS`n"
    )
    if ($correctedContent -eq $originalContent -and
        $originalContent -notmatch '(?m)^\s+LITERTLM_DEPS\s*$') {
        throw "LiteRT-LM constrained-decoding dependency target was not found in $constrainedDecodingCmakePath"
    }
    if ($correctedContent -ne $originalContent) {
        Set-Content -Path $constrainedDecodingCmakePath -Value $correctedContent -NoNewline
    }
}

function Ensure-LiteRtLmCompleteRuntimeTargets {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $loggingCmakePath = Join-Path $SourceRoot "runtime\util\CMakeLists.txt"
    $loggingContent = Get-Content -Path $loggingCmakePath -Raw
    if ($loggingContent -notmatch 'add_litertlm_library\(runtime_util_logging STATIC\s+logging\.cc') {
        $loggingContent = $loggingContent.Replace(
            'add_litertlm_library(runtime_util_logging INTERFACE)',
            "add_litertlm_library(runtime_util_logging STATIC`r`n  logging.cc`r`n)"
        ).Replace(
            "target_include_directories(runtime_util_logging`r`n  INTERFACE",
            "target_include_directories(runtime_util_logging`r`n  PUBLIC"
        ).Replace(
            "target_link_libraries(runtime_util_logging`r`n  INTERFACE",
            "target_link_libraries(runtime_util_logging`r`n  PUBLIC"
        )
        if ($loggingContent -notmatch 'add_litertlm_library\(runtime_util_logging STATIC\s+logging\.cc') {
            throw "LiteRT-LM logging target could not be made concrete in $loggingCmakePath"
        }
        Set-Content -Path $loggingCmakePath -Value $loggingContent -NoNewline
    }

    $runtimeTargets = @(
        @{
            Path = Join-Path $SourceRoot "runtime\util\CMakeLists.txt"
            Marker = 'runtime_util_log_tensor_buffer STATIC'
            Content = @'

# MindFlow final-binary closure: LiteRT engine dependencies omitted from CMake.
add_litertlm_library(runtime_util_log_tensor_buffer STATIC
  log_tensor_buffer.cc
)
target_include_directories(runtime_util_log_tensor_buffer
  PUBLIC ${GENERATED_SRC_DIR} ${LITERT_INCLUDE_DIR} ${LITERTLM_INCLUDE_PATHS}
)
target_link_libraries(runtime_util_log_tensor_buffer
  PUBLIC runtime_util_convert_tensor_buffer LITERTLM_DEPS
)
'@
        },
        @{
            Path = Join-Path $SourceRoot "runtime\executor\CMakeLists.txt"
            Marker = 'runtime_executor_llm_litert_npu_compiled_model_executor_utils STATIC'
            Content = @'

# MindFlow final-binary closure: LiteRT engine dependencies omitted from CMake.
add_litertlm_library(runtime_executor_llm_litert_npu_compiled_model_executor_utils STATIC
  llm_litert_npu_compiled_model_executor_utils.cc
)
target_include_directories(runtime_executor_llm_litert_npu_compiled_model_executor_utils
  PUBLIC ${GENERATED_SRC_DIR} ${LITERT_INCLUDE_DIR} ${LITERTLM_INCLUDE_PATHS}
)
target_link_libraries(runtime_executor_llm_litert_npu_compiled_model_executor_utils
  PUBLIC LITERTLM_DEPS
)
target_link_libraries(runtime_executor_llm_litert_npu_compiled_model_executor
  PUBLIC runtime_executor_llm_litert_npu_compiled_model_executor_utils
)
target_link_libraries(runtime_executor_llm_litert_compiled_model_executor
  PUBLIC runtime_util_log_tensor_buffer
)
'@
        },
        @{
            Path = Join-Path $SourceRoot "runtime\components\preprocessor\CMakeLists.txt"
            Marker = 'runtime_components_preprocessor_image_preprocessor_utils STATIC'
            Content = @'

# MindFlow final-binary closure: source present in v0.11.0 but omitted from CMake.
add_litertlm_library(runtime_components_preprocessor_image_preprocessor_utils STATIC
  image_preprocessor_utils.cc
)
target_include_directories(runtime_components_preprocessor_image_preprocessor_utils
  PUBLIC ${LITERTLM_INCLUDE_PATHS} ${GENERATED_SRC_DIR}
)
target_link_libraries(runtime_components_preprocessor_image_preprocessor_utils PUBLIC LITERTLM_DEPS)
'@
        },
        @{
            Path = Join-Path $SourceRoot "runtime\conversation\CMakeLists.txt"
            Marker = 'runtime_conversation_channel_util STATIC'
            Content = @'

# MindFlow final-binary closure: source present in v0.11.0 but omitted from CMake.
add_litertlm_library(runtime_conversation_channel_util STATIC
  channel_util.cc
)
target_include_directories(runtime_conversation_channel_util
  PUBLIC ${PKG_ROOT} ${LITERTLM_INCLUDE_PATHS}
)
target_link_libraries(runtime_conversation_channel_util PUBLIC LITERTLM_DEPS)
'@
        },
        @{
            Path = Join-Path $SourceRoot "runtime\conversation\model_data_processor\CMakeLists.txt"
            Marker = 'runtime_conversation_model_data_processor_gemma4_data_processor STATIC'
            Content = @'

# MindFlow final-binary closure: sources present in v0.11.0 but omitted from CMake.
add_litertlm_library(runtime_conversation_model_data_processor_gemma4_data_processor STATIC
  gemma4_data_processor.cc
)
target_include_directories(runtime_conversation_model_data_processor_gemma4_data_processor
  PUBLIC ${GENERATED_SRC_DIR} ${LITERTLM_INCLUDE_PATHS}
)
target_link_libraries(runtime_conversation_model_data_processor_gemma4_data_processor PUBLIC LITERTLM_DEPS)

add_litertlm_library(runtime_conversation_model_data_processor_fastvlm_data_processor STATIC
  fastvlm_data_processor.cc
)
target_include_directories(runtime_conversation_model_data_processor_fastvlm_data_processor
  PUBLIC ${GENERATED_SRC_DIR} ${LITERTLM_INCLUDE_PATHS}
)
target_link_libraries(runtime_conversation_model_data_processor_fastvlm_data_processor PUBLIC LITERTLM_DEPS)
'@
        }
    )

    foreach ($runtimeTarget in $runtimeTargets) {
        if (-not (Test-Path $runtimeTarget.Path)) {
            throw "LiteRT-LM runtime CMake file was not found: $($runtimeTarget.Path)"
        }
        $content = Get-Content -Path $runtimeTarget.Path -Raw
        if (-not $content.Contains($runtimeTarget.Marker)) {
            Set-Content -Path $runtimeTarget.Path -Value ($content.TrimEnd() + $runtimeTarget.Content + "`r`n") -NoNewline
        }
    }
}

function Ensure-LiteRtLmTokenizersUsesParentGenerator {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $tokenizersCmakePath = Join-Path $SourceRoot "cmake\packages\tokenizers\tokenizers.cmake"
    if (-not (Test-Path $tokenizersCmakePath)) {
        throw "LiteRT-LM tokenizers CMake file was not found: $tokenizersCmakePath"
    }

    $originalContent = Get-Content -Path $tokenizersCmakePath -Raw
    if ($originalContent -match [regex]::Escape('-G "${CMAKE_GENERATOR}"')) {
        return
    }

    $configureCommand = '${CMAKE_COMMAND} -S <SOURCE_DIR> -B <BINARY_DIR>'
    $replacement = @'
${CMAKE_COMMAND} -S <SOURCE_DIR> -B <BINARY_DIR>
        -G "${CMAKE_GENERATOR}"
        -DCMAKE_MAKE_PROGRAM=${CMAKE_MAKE_PROGRAM}
'@.TrimEnd()
    if (-not $originalContent.Contains($configureCommand)) {
        throw "LiteRT-LM tokenizers configure command was not found in $tokenizersCmakePath"
    }

    $patchedContent = $originalContent.Replace($configureCommand, $replacement)
    $externalProjectEnd = @'
        "-DCMAKE_PREFIX_PATH=${ABSL_INSTALL_PREFIX};${PROTO_INSTALL_PREFIX};${SENTENCE_INSTALL_PREFIX}"
  )
'@
    $externalProjectReplacement = @'
        "-DCMAKE_PREFIX_PATH=${ABSL_INSTALL_PREFIX};${PROTO_INSTALL_PREFIX};${SENTENCE_INSTALL_PREFIX}"
    BUILD_COMMAND
      ${CMAKE_COMMAND} --build <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
    INSTALL_COMMAND
      ${CMAKE_COMMAND} --install <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
  )
'@
    if (-not $patchedContent.Contains($externalProjectEnd)) {
        throw "LiteRT-LM tokenizers ExternalProject end was not found in $tokenizersCmakePath"
    }
    $patchedContent = $patchedContent.Replace($externalProjectEnd, $externalProjectReplacement)

    Set-Content -Path $tokenizersCmakePath -Value $patchedContent -NoNewline
}

function Remove-LiteRtLmMismatchedTokenizersBuildCache {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BuildDir
    )

    $tokenizersBuildDir = Join-Path $BuildDir "external\tokenizers-cpp\src\tokenizers-cpp_external-build"
    $cachePath = Join-Path $tokenizersBuildDir "CMakeCache.txt"
    if (-not (Test-Path $cachePath)) {
        return
    }

    $cacheContent = Get-Content -Path $cachePath -Raw
    if ($cacheContent -notmatch '(?m)^CMAKE_GENERATOR:INTERNAL=Ninja\s*$') {
        Write-Host "Removing tokenizers-cpp cache created with a non-Ninja generator..."
        Remove-DirectoryRobustly -Path $tokenizersBuildDir
    }
}

function Ensure-LiteRtLmTfliteUsesUpstreamProfilingProtos {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $tfliteShimsPath = Join-Path $SourceRoot "cmake\packages\tflite\tflite_shims.cmake"
    if (-not (Test-Path $tfliteShimsPath)) {
        throw "LiteRT-LM TFLite shims file was not found: $tfliteShimsPath"
    }

    $originalContent = Get-Content -Path $tfliteShimsPath -Raw
    if ($originalContent -notmatch 'generate_protobuf\(tflite_profiling') {
        return
    }

    $protoGenerationBlock = @'
set(LITERTLM_PROTO_FILES
    "${TFLITE_SRC_DIR}/profiling/proto/profiling_info.proto"
    "${TFLITE_SRC_DIR}/profiling/proto/model_runtime_info.proto"
)

add_library(tflite_profiling STATIC ${PROFILING_SRCS})
generate_protobuf(tflite_profiling ${TENSORFLOW_SOURCE_DIR})
'@
    $upstreamProtoBlock = @'
add_library(tflite_profiling STATIC ${PROFILING_SRCS})
'@
    if (-not $originalContent.Contains($protoGenerationBlock)) {
        throw "LiteRT-LM duplicate TFLite profiling proto block was not found in $tfliteShimsPath"
    }
    $patchedContent = $originalContent.Replace($protoGenerationBlock, $upstreamProtoBlock)
    $patchedContent = $patchedContent.Replace(
        'target_link_libraries(tflite_profiling PRIVATE',
        "target_link_libraries(tflite_profiling PRIVATE`r`n    profiling_info_proto`r`n    model_runtime_info_proto"
    )
    Set-Content -Path $tfliteShimsPath -Value $patchedContent -NoNewline
}

function Ensure-LiteRtLmUsesExistingWindowsHostFlatc {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $litertPackagePath = Join-Path $SourceRoot "cmake\packages\litert\litert.cmake"
    $litertPatcherPath = Join-Path $SourceRoot "cmake\packages\litert\litert_patcher.cmake"
    if (-not (Test-Path $litertPackagePath)) {
        throw "LiteRT package CMake file was not found: $litertPackagePath"
    }
    if (-not (Test-Path $litertPatcherPath)) {
        throw "LiteRT patcher CMake file was not found: $litertPatcherPath"
    }

    $packageContent = Get-Content -Path $litertPackagePath -Raw
    if ($packageContent -notmatch [regex]::Escape('-DTFLITE_HOST_TOOLS_DIR=${LITERTLM_HOST_FLATC_BIN_DIR}')) {
        $flatcArgument = '    -DFLATBUFFERS_FLATC_EXECUTABLE=${FLATC_EXECUTABLE}'
        $hostToolsArguments = @'
    -DTFLITE_HOST_TOOLS_DIR=${LITERTLM_HOST_FLATC_BIN_DIR}
    -DFLATBUFFERS_FLATC_EXECUTABLE=${FLATC_EXECUTABLE}
'@.TrimEnd()
        if (-not $packageContent.Contains($flatcArgument)) {
            throw "LiteRT flatc CMake argument was not found in $litertPackagePath"
        }
        $packageContent = $packageContent.Replace($flatcArgument, $hostToolsArguments)
        Set-Content -Path $litertPackagePath -Value $packageContent -NoNewline
    }

    $patcherContent = Get-Content -Path $litertPatcherPath -Raw
    if ($patcherContent -notmatch 'MindFlow: reuse the supplied Windows host flatc') {
        $windowsFlatcPatch = @'

# MindFlow: reuse the supplied Windows host flatc instead of asking LiteRT to
# configure a nested Visual Studio host build during Android cross-compilation.
patch_file_content("${LITERT_SRC_DIR}/core/model/CMakeLists.txt"
    [=[if(TFLITE_HOST_TOOLS_DIR AND EXISTS "${TFLITE_HOST_TOOLS_DIR}/flatc")
  set(FLATC_EXECUTABLE "${TFLITE_HOST_TOOLS_DIR}/flatc")]=]
    [=[if(TFLITE_HOST_TOOLS_DIR AND EXISTS "${TFLITE_HOST_TOOLS_DIR}/flatc.exe")
  set(FLATC_EXECUTABLE "${TFLITE_HOST_TOOLS_DIR}/flatc.exe")
elseif(TFLITE_HOST_TOOLS_DIR AND EXISTS "${TFLITE_HOST_TOOLS_DIR}/flatc")
  set(FLATC_EXECUTABLE "${TFLITE_HOST_TOOLS_DIR}/flatc")]=]
    FALSE
)
'@
        Set-Content -Path $litertPatcherPath -Value ($patcherContent.TrimEnd() + $windowsFlatcPatch + "`r`n") -NoNewline
    }
}

function Ensure-LiteRtLmAndroidNdkPropagation {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $toolchainPath = Join-Path $SourceRoot "cmake\toolchains\litertlm_android.toolchain.cmake"
    if (-not (Test-Path $toolchainPath)) {
        throw "LiteRT-LM Android toolchain file was not found: $toolchainPath"
    }

    $toolchainContent = Get-Content -Path $toolchainPath -Raw
    $legacyNdkBlock = @'
if(NOT DEFINED CMAKE_ANDROID_NDK)
    set(CMAKE_ANDROID_NDK "${_LITERTLM_NDK_ROOT}" CACHE PATH "Path to the Android NDK (Native)")
endif()
'@
    $propagatedNdkBlock = @'
if(NOT DEFINED CMAKE_ANDROID_NDK OR CMAKE_ANDROID_NDK STREQUAL "")
    set(CMAKE_ANDROID_NDK "${ANDROID_NDK_ROOT}" CACHE PATH "Path to the Android NDK (Native)" FORCE)
endif()
'@
    if ($toolchainContent.Contains($legacyNdkBlock)) {
        $toolchainContent = $toolchainContent.Replace($legacyNdkBlock, $propagatedNdkBlock)
    } elseif ($toolchainContent -notmatch 'CMAKE_ANDROID_NDK OR CMAKE_ANDROID_NDK STREQUAL') {
        throw "LiteRT-LM Android NDK propagation block was not found in $toolchainPath"
    }

    if ($toolchainContent -notmatch 'MindFlow: preserve the NDK root across nested try_compile') {
        $ndkEnvironmentFallback = @'
# MindFlow: preserve the NDK root across nested try_compile projects. The NDK
# toolchain replaces CMAKE_TRY_COMPILE_PLATFORM_VARIABLES, but the environment
# remains available to every nested CMake process.
if((NOT DEFINED ANDROID_NDK_ROOT OR ANDROID_NDK_ROOT STREQUAL "") AND
   DEFINED ENV{ANDROID_NDK_ROOT} AND NOT "$ENV{ANDROID_NDK_ROOT}" STREQUAL "")
    set(ANDROID_NDK_ROOT "$ENV{ANDROID_NDK_ROOT}" CACHE PATH "Path to the Android NDK" FORCE)
endif()

'@
        $ndkBlockStart = 'if(NOT DEFINED CMAKE_ANDROID_NDK OR CMAKE_ANDROID_NDK STREQUAL "")'
        if (-not $toolchainContent.Contains($ndkBlockStart)) {
            throw "LiteRT-LM Android NDK fallback insertion point was not found in $toolchainPath"
        }
        $toolchainContent = $toolchainContent.Replace($ndkBlockStart, $ndkEnvironmentFallback + $ndkBlockStart)
    }

    Set-Content -Path $toolchainPath -Value $toolchainContent -NoNewline
}

function Ensure-LiteRtLmWritesCompleteCcOptionsShim {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $patcherPath = Join-Path $SourceRoot "cmake\packages\litert\litert_patcher.cmake"
    if (-not (Test-Path $patcherPath)) {
        throw "LiteRT patcher CMake file was not found: $patcherPath"
    }

    $patcherContent = Get-Content -Path $patcherPath -Raw
    $truncatedShimBlock = @'
file(READ "${LITERT_PACKAGE_DIR}/shims/litert_cc_options_shim.cmake" litert_cc_options_shim_CONTENT)
patch_file_content("${LITERT_SRC_DIR}/cc/options/CMakeLists.txt"
    "cmake_minimum_required\\(VERSION 3.20\\).*"
    ${litert_cc_options_shim_CONTENT}
    TRUE
)
'@
    $completeShimBlock = @'
file(READ "${LITERT_PACKAGE_DIR}/shims/litert_cc_options_shim.cmake" litert_cc_options_shim_CONTENT)
# file(WRITE) preserves the complete multi-line shim. Passing its content as an
# unquoted function argument truncates it at CMake list separators.
file(WRITE "${LITERT_SRC_DIR}/cc/options/CMakeLists.txt" "${litert_cc_options_shim_CONTENT}")
'@
    if ($patcherContent.Contains($truncatedShimBlock)) {
        $patcherContent = $patcherContent.Replace($truncatedShimBlock, $completeShimBlock)
        Set-Content -Path $patcherPath -Value $patcherContent -NoNewline
    } elseif ($patcherContent -notmatch 'file\(WRITE "\$\{LITERT_SRC_DIR\}/cc/options/CMakeLists.txt"') {
        throw "LiteRT C++ options shim insertion block was not found in $patcherPath"
    }
}

function Ensure-LiteRtLmRe2UsesInstalledAbslConfig {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $re2PackagePath = Join-Path $SourceRoot "cmake\packages\re2\re2.cmake"
    if (-not (Test-Path $re2PackagePath)) {
        throw "LiteRT-LM RE2 package CMake file was not found: $re2PackagePath"
    }

    $re2Content = Get-Content -Path $re2PackagePath -Raw
    $cachedConfigArgument = '      -Dabsl_DIR=${absl_DIR}'
    $installedConfigArgument = '      -Dabsl_DIR=${ABSL_INSTALL_PREFIX}/lib/cmake/absl'
    if ($re2Content.Contains($cachedConfigArgument)) {
        $re2Content = $re2Content.Replace($cachedConfigArgument, $installedConfigArgument)
    } elseif (-not $re2Content.Contains($installedConfigArgument)) {
        throw "LiteRT-LM RE2 Abseil config argument was not found in $re2PackagePath"
    }

    if ($re2Content -match '(?m)^      main\s*$') {
        $re2Content = $re2Content -replace '(?m)^      main\s*$', '      972a15cedd008d846f1a39b2e88ce48d7f166cbd'
    } elseif ($re2Content -notmatch '972a15cedd008d846f1a39b2e88ce48d7f166cbd') {
        throw "LiteRT-LM RE2 Git revision was not found in $re2PackagePath"
    }

    if ($re2Content -notmatch 'GIT_TAG\s*\r?\n\s+972a15cedd008d846f1a39b2e88ce48d7f166cbd\s*\r?\n\s+UPDATE_DISCONNECTED') {
        $pinnedRe2Tag = "      972a15cedd008d846f1a39b2e88ce48d7f166cbd`r`n    UPDATE_DISCONNECTED`r`n      TRUE"
        $re2Content = $re2Content.Replace('      972a15cedd008d846f1a39b2e88ce48d7f166cbd', $pinnedRe2Tag)
    }

    Set-Content -Path $re2PackagePath -Value $re2Content -NoNewline
}

function Ensure-LiteRtLmPinnedLiteRtCheckout {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $litertPackagePath = Join-Path $SourceRoot "cmake\packages\litert\litert.cmake"
    if (-not (Test-Path $litertPackagePath)) {
        throw "LiteRT package CMake file was not found: $litertPackagePath"
    }

    $litertContent = Get-Content -Path $litertPackagePath -Raw
    $originalLitertContent = $litertContent
    $staleCmakeTag = '    fb16353a648922cb6c67a8e9a7a9ebc946360ad2 #Updated on 2026-03-24'
    $releaseWorkspaceTag = '    47615eb6eaec25e8dfcd1aba922c560a57cba0a2 # Matches v0.11.0 WORKSPACE LITERT_REF'
    if ($litertContent.Contains($staleCmakeTag)) {
        $litertContent = $litertContent.Replace($staleCmakeTag, $releaseWorkspaceTag)
    } elseif (-not $litertContent.Contains($releaseWorkspaceTag)) {
        throw "LiteRT-LM v0.11.0 LiteRT Git revision was not found in $litertPackagePath"
    }
    if ($litertContent -notmatch 'GIT_TAG\s*\r?\n\s+47615eb6eaec25e8dfcd1aba922c560a57cba0a2[^\r\n]*\r?\n\s+UPDATE_DISCONNECTED') {
        $disconnectedTag = $releaseWorkspaceTag + "`r`n  UPDATE_DISCONNECTED`r`n    TRUE"
        $litertContent = $litertContent.Replace($releaseWorkspaceTag, $disconnectedTag)
    }

    $stalePatchCommand = '  PATCH_COMMAND\r?\n    git checkout -- \. && git clean -df'
    if ($litertContent -match $stalePatchCommand) {
        $safePatchCommand = @'
  PATCH_COMMAND
    ${CMAKE_COMMAND} -E rm -f ${LITERT_SOURCE_DIR}/.git/index.lock
    COMMAND git checkout -- .
    COMMAND git clean -df
'@
        $litertContent = [regex]::Replace(
            $litertContent,
            $stalePatchCommand,
            $safePatchCommand,
            1
        )
    } elseif ($litertContent -notmatch 'PATCH_COMMAND\s+\$\{CMAKE_COMMAND\} -E rm -f \$\{LITERT_SOURCE_DIR\}/\.git/index\.lock\s+COMMAND git checkout -- \.') {
        throw "LiteRT generated checkout cleanup command was not found in $litertPackagePath"
    }
    if ($litertContent -ne $originalLitertContent) {
        Set-Content -Path $litertPackagePath -Value $litertContent -NoNewline
    }
}

function Ensure-LiteRtLmOfflineStableFetchContent {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $fetchContentPath = Join-Path $SourceRoot "cmake\modules\fetch_content.cmake"
    if (-not (Test-Path $fetchContentPath)) {
        throw "LiteRT-LM FetchContent module was not found: $fetchContentPath"
    }

    $fetchContent = Get-Content -Path $fetchContentPath -Raw
    $updatesMarker = @'
# Reuse populated source checkouts without contacting the network on each
# configure. Initial population still downloads a missing dependency.
set(FETCHCONTENT_UPDATES_DISCONNECTED ON CACHE BOOL
    "Reuse pinned FetchContent checkouts without network updates" FORCE)
'@
    if (-not $fetchContent.Contains('set(FETCHCONTENT_UPDATES_DISCONNECTED ON CACHE BOOL')) {
        if (-not $fetchContent.Contains('include(FetchContent)')) {
            throw "FetchContent include was not found in $fetchContentPath"
        }
        $fetchContent = $fetchContent.Replace(
            'include(FetchContent)',
            "include(FetchContent)`r`n`r`n$updatesMarker"
        )
    }

    $stbPattern = '(?s)(FetchContent_Declare\(\s*stb_lib\s+GIT_REPOSITORY\s+https://github\.com/nothings/stb\.git\s+GIT_TAG\s+)(?:master|31c1ad37456438565541f4919958214b6e762fb4)(\s+)(?:GIT_SHALLOW\s+true\s+)?(SOURCE_DIR)'
    if ($fetchContent -notmatch $stbPattern) {
        throw "LiteRT-LM STB FetchContent declaration was not found in $fetchContentPath"
    }
    $fetchContent = [regex]::Replace(
        $fetchContent,
        $stbPattern,
        '${1}31c1ad37456438565541f4919958214b6e762fb4${2}${3}',
        1
    )

    $zlibPattern = '(?s)(FetchContent_Declare\(\s*zlib_lib\s+GIT_REPOSITORY\s+https://github\.com/madler/zlib\s+GIT_TAG\s+)(?:master|da607da739fa6047df13e66a2af6b8bec7c2a498)(\s+)(?:GIT_SHALLOW\s+true\s+)?(SOURCE_DIR)'
    if ($fetchContent -notmatch $zlibPattern) {
        throw "LiteRT-LM zlib FetchContent declaration was not found in $fetchContentPath"
    }
    $fetchContent = [regex]::Replace(
        $fetchContent,
        $zlibPattern,
        '${1}da607da739fa6047df13e66a2af6b8bec7c2a498${2}${3}',
        1
    )

    Set-Content -Path $fetchContentPath -Value $fetchContent -NoNewline

    $openClPackagePath = Join-Path $SourceRoot "cmake\packages\opencl\opencl.cmake"
    if (-not (Test-Path $openClPackagePath)) {
        throw "LiteRT-LM OpenCL package was not found: $openClPackagePath"
    }

    $openClContent = Get-Content -Path $openClPackagePath -Raw
    if (-not $openClContent.Contains('UPDATE_DISCONNECTED TRUE')) {
        $openClTagLine = '  GIT_TAG        v2024.05.08'
        if (-not $openClContent.Contains($openClTagLine)) {
            throw "Pinned LiteRT-LM OpenCL headers declaration was not found in $openClPackagePath"
        }
        $openClContent = $openClContent.Replace(
            $openClTagLine,
            "$openClTagLine`r`n  UPDATE_DISCONNECTED TRUE"
        )
        Set-Content -Path $openClPackagePath -Value $openClContent -NoNewline
    }
}

function Ensure-LiteRtLmHeaderSchemaGeneration {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceRoot
    )

    $schemaCmakePath = Join-Path $SourceRoot "schema\core\CMakeLists.txt"
    if (-not (Test-Path $schemaCmakePath)) {
        throw "LiteRT-LM core schema CMake file was not found: $schemaCmakePath"
    }

    $schemaContent = Get-Content -Path $schemaCmakePath -Raw
    if ($schemaContent -match 'MindFlow: generate the FlatBuffers header before consumers compile') {
        return
    }

    $headerSchemaTarget = @'
add_library(LiteRTLM::Schema::Core::HeaderSchema ALIAS schema_core_litertlm_header_schema)
'@
    $headerSchemaGeneration = @'
add_library(LiteRTLM::Schema::Core::HeaderSchema ALIAS schema_core_litertlm_header_schema)

# MindFlow: generate the FlatBuffers header before consumers compile. Upstream
# copied the .fbs source but did not connect flatc or its output to the graph.
set(LITERTLM_HEADER_SCHEMA_GENERATED
  "${GENERATED_SRC_DIR}/schema/core/litertlm_header_schema_generated.h"
)
file(MAKE_DIRECTORY "${GENERATED_SRC_DIR}/schema/core")
add_custom_command(
  OUTPUT "${LITERTLM_HEADER_SCHEMA_GENERATED}"
  COMMAND "${FLATC_EXECUTABLE}"
    --cpp --gen-object-api --reflect-names --gen-mutable
    -o "${GENERATED_SRC_DIR}/schema/core"
    "${LITERTLM_PROJECT_ROOT}/schema/core/litertlm_header_schema.fbs"
  DEPENDS
    "${LITERTLM_PROJECT_ROOT}/schema/core/litertlm_header_schema.fbs"
    LiteRTLM::flatbuffers::flatc
  COMMENT "Generating LiteRT-LM header FlatBuffers schema"
  VERBATIM
)
add_custom_target(litertlm_header_schema_gen
  DEPENDS "${LITERTLM_HEADER_SCHEMA_GENERATED}"
)
add_dependencies(schema_core_litertlm_header_schema litertlm_header_schema_gen)
target_sources(schema_core_litertlm_header_schema
  INTERFACE "${LITERTLM_HEADER_SCHEMA_GENERATED}"
)
'@
    if (-not $schemaContent.Contains($headerSchemaTarget)) {
        throw "LiteRT-LM header schema target was not found in $schemaCmakePath"
    }
    $schemaContent = $schemaContent.Replace($headerSchemaTarget, $headerSchemaGeneration)
    Set-Content -Path $schemaCmakePath -Value $schemaContent -NoNewline
}

function Build-LiteRtLmCApiSharedLibrary {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Root,
        [Parameter(Mandatory = $true)]
        [string]$Abi,
        [switch]$Incremental
    )

    $shortAbi = $Abi -replace "[^A-Za-z0-9]", ""
    $buildDir = Join-Path $ScriptRoot "_lmrt-$shortAbi"
    $cmakeSource = $Root
    $toolchainFile = Join-Path $Root "cmake\toolchains\litertlm_android.toolchain.cmake"
    $toolchainScript = Join-Path $Root "cmake\toolchains\litertlm_android.script.cmake"
    $previousPath = $env:PATH
    $previousInclude = $env:INCLUDE
    $previousLib = $env:LIB
    $previousLibPath = $env:LIBPATH
    $previousCc = $env:CC
    $previousCxx = $env:CXX
    $previousTargetCxxFlags = $env:TARGET_CXXFLAGS
    $previousTargetCFlags = $env:TARGET_CFLAGS
    $previousAndroidCxxFlags = ${env:CXXFLAGS_aarch64-linux-android}
    $previousAndroidCxxFlagsAlt = $env:CXXFLAGS_aarch64_linux_android
    $previousAndroidCFlags = ${env:CFLAGS_aarch64-linux-android}
    $previousAndroidCFlagsAlt = $env:CFLAGS_aarch64_linux_android
    $previousAndroidNdkRoot = $env:ANDROID_NDK_ROOT
    $previousGitConfigCount = $env:GIT_CONFIG_COUNT
    $previousGitConfigKey0 = $env:GIT_CONFIG_KEY_0
    $previousGitConfigValue0 = $env:GIT_CONFIG_VALUE_0
    $hostClPath = $null
    $hostLinkPath = $null
    $hostRcPath = $null
    $hostMtPath = $null
    $hostTools = $null
    $androidTriple = switch ($Abi) {
        "arm64-v8a" { "aarch64-linux-android" }
        "x86_64" { "x86_64-linux-android" }
        default { throw "Unsupported LiteRT-LM ABI: $Abi" }
    }
    $androidCcWrapper = (Join-Path $TOOLCHAIN_BIN "${androidTriple}28-clang.cmd").Replace('\', '/')
    $androidCxxWrapper = (Join-Path $TOOLCHAIN_BIN "${androidTriple}28-clang++.cmd").Replace('\', '/')
    $androidCargoLinker = (Join-Path $TOOLCHAIN_BIN "${androidTriple}28-clang.cmd").Replace('\', '/')
    $androidArPath = (Join-Path $TOOLCHAIN_BIN "llvm-ar.exe").Replace('\', '/')

    if (-not $Incremental -and (Test-Path $buildDir)) {
        Remove-DirectoryRobustly -Path $buildDir
    }

    Ensure-LiteRtLmSharedCApiTarget -SourceRoot $Root
    Ensure-LiteRtLmConstrainedDecodingDependencyTarget -SourceRoot $Root
    Ensure-LiteRtLmCompleteRuntimeTargets -SourceRoot $Root
    Ensure-LiteRtLmTokenizersUsesParentGenerator -SourceRoot $Root
    Ensure-LiteRtLmTfliteUsesUpstreamProfilingProtos -SourceRoot $Root
    Ensure-LiteRtLmUsesExistingWindowsHostFlatc -SourceRoot $Root
    Ensure-LiteRtLmAndroidNdkPropagation -SourceRoot $Root
    Ensure-LiteRtLmWritesCompleteCcOptionsShim -SourceRoot $Root
    Ensure-LiteRtLmRe2UsesInstalledAbslConfig -SourceRoot $Root
    Ensure-LiteRtLmPinnedLiteRtCheckout -SourceRoot $Root
    Ensure-LiteRtLmOfflineStableFetchContent -SourceRoot $Root
    Ensure-LiteRtLmHeaderSchemaGeneration -SourceRoot $Root

    try {
        Import-CmdEnvironment -BatchFile $VS_DEV_CMD -Arguments "-no_logo -arch=x64 -host_arch=x64"
        $mergedPathEntries = @(
            $PreferredToolPaths +
            ($env:PATH -split ";" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        )
        $env:PATH = ($mergedPathEntries | Select-Object -Unique) -join ";"
        Remove-Item -Path Env:CC -ErrorAction SilentlyContinue
        Remove-Item -Path Env:CXX -ErrorAction SilentlyContinue
        $hostClCommand = Get-Command cl.exe -ErrorAction Stop
        $hostClPath = $hostClCommand.Source.Replace('\', '/')
        $hostLinkCommand = Get-Command link.exe -ErrorAction Stop
        $hostLinkPath = $hostLinkCommand.Source.Replace('\', '/')
        $hostRcCommand = Get-Command rc.exe -ErrorAction Stop
        $hostRcPath = $hostRcCommand.Source.Replace('\', '/')
        $hostMtCommand = Get-Command mt.exe -ErrorAction Stop
        $hostMtPath = $hostMtCommand.Source.Replace('\', '/')
        $hostTools = Ensure-LiteRtLmHostGenerationTools
        $androidCargoFlags = "-D_LIBCPP_HAS_NO_COND_CLOCKWAIT"
        Set-Item -Path "Env:TARGET_CXXFLAGS" -Value $androidCargoFlags
        Set-Item -Path "Env:TARGET_CFLAGS" -Value $androidCargoFlags
        Set-Item -Path "Env:CXXFLAGS_aarch64-linux-android" -Value $androidCargoFlags
        Set-Item -Path "Env:CXXFLAGS_aarch64_linux_android" -Value $androidCargoFlags
        Set-Item -Path "Env:CFLAGS_aarch64-linux-android" -Value $androidCargoFlags
        Set-Item -Path "Env:CFLAGS_aarch64_linux_android" -Value $androidCargoFlags
        Set-Item -Path "Env:ANDROID_NDK_ROOT" -Value $NDK_PATH
        Set-Item -Path "Env:GIT_CONFIG_COUNT" -Value "1"
        Set-Item -Path "Env:GIT_CONFIG_KEY_0" -Value "core.longpaths"
        Set-Item -Path "Env:GIT_CONFIG_VALUE_0" -Value "true"

        $configureArgs = @(
            "-S", $cmakeSource,
            "-B", $buildDir,
            "-G", "Ninja",
            "-DCMAKE_MAKE_PROGRAM=$NINJA_PATH",
            "-DCMAKE_TOOLCHAIN_FILE=$toolchainFile",
            "-DLITERTLM_TOOLCHAIN_SCRIPT=$toolchainScript",
            "-DANDROID_NDK_ROOT=$NDK_PATH",
            "-DCMAKE_ANDROID_NDK=$NDK_PATH",
            "-DANDROID_ABI=$Abi",
            "-DANDROID_PLATFORM=android-28",
            "-DCMAKE_C_COMPILER=$androidCcWrapper",
            "-DCMAKE_CXX_COMPILER=$androidCxxWrapper",
            "-DLITERTLM_HOST_C_COMPILER=$hostClPath",
            "-DLITERTLM_HOST_CXX_COMPILER=$hostClPath",
            "-DLITERTLM_HOST_LINKER=$hostLinkPath",
            "-DLITERTLM_HOST_RC_COMPILER=$hostRcPath",
            "-DLITERTLM_HOST_MT=$hostMtPath",
            "-DLITERTLM_HOST_PROTOC=$($hostTools.Protoc.Replace('\', '/'))",
            "-DLITERTLM_HOST_PROTOC_BIN_DIR=$($hostTools.ProtocBinDir.Replace('\', '/'))",
            "-DLITERTLM_HOST_FLATC=$($hostTools.Flatc.Replace('\', '/'))",
            "-DLITERTLM_HOST_FLATC_BIN_DIR=$($hostTools.FlatcBinDir.Replace('\', '/'))"
        )

        & $CMAKE_PATH @configureArgs | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM runtime configure failed."
        }

        $innerConfigureTarget = "litert_lm/stamps/litert_lm-configure"
        & $CMAKE_PATH --build $buildDir --target $innerConfigureTarget | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM runtime inner configure failed."
        }

        $innerBuildDir = Join-Path $buildDir "litert_lm\build"
        Repair-LiteRtLmCorrosionAndroidToolchainBindings -BuildDir $innerBuildDir
        & $CMAKE_PATH --build $buildDir --target $innerConfigureTarget | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM runtime inner reconfigure after Corrosion patch failed."
        }
        $innerSourceDir = Join-Path $Root "cmake\packages\litert_lm"
        # The Android NDK toolchain appends its baseline flags when CMake is
        # explicitly re-run. Clear only the cached aggregate values first so
        # repeated incremental builds do not duplicate them indefinitely.
        & $CMAKE_PATH -U "CMAKE_C_FLAGS" -U "CMAKE_CXX_FLAGS" -S $innerSourceDir -B $innerBuildDir | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM runtime explicit inner configure failed."
        }
        Remove-LiteRtLmMismatchedTokenizersBuildCache -BuildDir $innerBuildDir
        Sync-LiteRtLmGeneratedRuntimeSources -SourceRoot $Root -BuildDir $innerBuildDir
        Repair-LiteRtLmCargoAndroidToolchainBindings `
            -BuildDir $innerBuildDir `
            -AndroidTriple $androidTriple `
            -CargoLinkerWrapper $androidCargoLinker `
            -CcWrapper $androidCcWrapper `
            -CxxWrapper $androidCxxWrapper `
            -ArPath $androidArPath

        & $CMAKE_PATH --build $innerBuildDir --target litertlm_cxx_bridge --parallel 1 | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM Rust CxxBridge build failed."
        }

        & $CMAKE_PATH --build $innerBuildDir --target c_engine_shared --parallel 1 | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM runtime build failed."
        }

        $sharedLib = Get-ChildItem -Path $innerBuildDir -File -Filter "liblitert_lm_c_api.so" -Recurse |
            Sort-Object FullName |
            Select-Object -First 1
        if ($null -eq $sharedLib) {
            throw "LiteRT-LM runtime build completed but liblitert_lm_c_api.so was not found under $buildDir"
        }

        $engineSymbols = & $LLVM_NM_PATH --defined-only --demangle $sharedLib.FullName 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM runtime symbol inspection failed for $($sharedLib.FullName)"
        }
        $engineSymbolText = $engineSymbols | Out-String
        if ($engineSymbolText -notmatch '_engine_registerer_') {
            throw "LiteRT-LM runtime does not retain the LiteRT engine registration object: $($sharedLib.FullName)"
        }

        # Remove debug and local-only symbols before this release artifact is
        # copied into jniLibs. Dynamic C API exports remain available.
        & $LLVM_STRIP_PATH --strip-unneeded $sharedLib.FullName
        if ($LASTEXITCODE -ne 0) {
            throw "LiteRT-LM runtime strip failed for $($sharedLib.FullName)"
        }

        return $sharedLib.FullName
    }
    finally {
        $env:PATH = $previousPath
        Restore-OptionalEnvVar -Name "INCLUDE" -Value $previousInclude
        Restore-OptionalEnvVar -Name "LIB" -Value $previousLib
        Restore-OptionalEnvVar -Name "LIBPATH" -Value $previousLibPath
        Restore-OptionalEnvVar -Name "CC" -Value $previousCc
        Restore-OptionalEnvVar -Name "CXX" -Value $previousCxx
        Restore-OptionalEnvVar -Name "TARGET_CXXFLAGS" -Value $previousTargetCxxFlags
        Restore-OptionalEnvVar -Name "TARGET_CFLAGS" -Value $previousTargetCFlags
        Restore-OptionalEnvVar -Name "CXXFLAGS_aarch64-linux-android" -Value $previousAndroidCxxFlags
        Restore-OptionalEnvVar -Name "CXXFLAGS_aarch64_linux_android" -Value $previousAndroidCxxFlagsAlt
        Restore-OptionalEnvVar -Name "CFLAGS_aarch64-linux-android" -Value $previousAndroidCFlags
        Restore-OptionalEnvVar -Name "CFLAGS_aarch64_linux_android" -Value $previousAndroidCFlagsAlt
        Restore-OptionalEnvVar -Name "ANDROID_NDK_ROOT" -Value $previousAndroidNdkRoot
        Restore-OptionalEnvVar -Name "GIT_CONFIG_COUNT" -Value $previousGitConfigCount
        Restore-OptionalEnvVar -Name "GIT_CONFIG_KEY_0" -Value $previousGitConfigKey0
        Restore-OptionalEnvVar -Name "GIT_CONFIG_VALUE_0" -Value $previousGitConfigValue0
    }
}

function Prepare-LiteRtLmPackage {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Root,
        [Parameter(Mandatory = $true)]
        [string]$Abi,
        [switch]$Incremental
    )

    $compatDir = Ensure-LiteRtLmCompatibilityLayout -Root $Root -Abi $Abi
    $cApiLibraryPath = Join-Path $compatDir "liblitert_lm_c_api.so"
    if (-not (Test-Path $cApiLibraryPath)) {
        throw "LiteRT-LM prebuilt core runtime was not found: $cApiLibraryPath"
    }

    return $compatDir
}

function Get-CMakeCacheValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CachePath,
        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    if (-not (Test-Path $CachePath)) {
        return $null
    }

    $prefix = "${Key}:"
    $line = Get-Content $CachePath | Where-Object { $_.StartsWith($prefix) } | Select-Object -First 1
    if (-not $line) {
        return $null
    }

    $parts = $line -split "=", 2
    if ($parts.Count -lt 2) {
        return $null
    }

    return $parts[1].Trim()
}

function Normalize-CMakeBool {
    param(
        [string]$Value
    )

    if ($null -eq $Value) {
        return $null
    }
    $normalized = $Value.Trim().ToUpperInvariant()
    switch ($normalized) {
        "ON" { return "TRUE" }
        "YES" { return "TRUE" }
        "1" { return "TRUE" }
        "TRUE" { return "TRUE" }
        "OFF" { return "FALSE" }
        "NO" { return "FALSE" }
        "0" { return "FALSE" }
        "FALSE" { return "FALSE" }
        default { return $normalized }
    }
}

function Remove-DirectoryRobustly {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    for ($attempt = 0; $attempt -lt 3; $attempt++) {
        if (-not (Test-Path $Path)) {
            return
        }
        try {
            Remove-Item -Recurse -Force $Path
            return
        } catch {
            if ($attempt -ge 2) {
                throw
            }
            Start-Sleep -Milliseconds (250 * ($attempt + 1))
        }
    }
}

function Move-PathRobustly {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Destination
    )

    for ($attempt = 0; $attempt -lt 8; $attempt++) {
        try {
            Move-Item -Path $Path -Destination $Destination -Force
            return
        } catch {
            if ($attempt -ge 7) {
                throw
            }
            Start-Sleep -Milliseconds (400 * ($attempt + 1))
        }
    }
}

Push-Location $ScriptRoot
try {
    $RuntimeContractPath = Join-Path $ScriptRoot "runtime_contract.json"
    $RuntimeContract = Get-NativeRuntimeContract -ContractPath $RuntimeContractPath
    $VendoredLiteRtLmTag = Get-LiteRtLmVendoredTag -RuntimeContract $RuntimeContract
    if ($BuildLiteRtLmCoreOnly) {
        if ([string]::IsNullOrWhiteSpace($LiteRtLmRoot)) {
            throw "-BuildLiteRtLmCoreOnly requires -LiteRtLmRoot pointing to the exact LiteRT-LM source tree."
        }
        $builtCore = Build-LiteRtLmCApiSharedLibrary `
            -Root $LiteRtLmRoot `
            -Abi $ABI `
            -Incremental:$Incremental
        Write-Output "LITERT_LM_CORE=$builtCore"
        return
    }
    if ([string]::IsNullOrWhiteSpace($NativeBuildStamp)) {
        $NativeBuildStamp = $RuntimeContract.nativeBuildStamp
    }
    if ([string]::IsNullOrWhiteSpace($RuntimeCompatibilityVersion)) {
        $RuntimeCompatibilityVersion = $RuntimeContract.runtimeCompatibilityVersion
    }
    if ($EnableLiteRtLm.IsPresent) {
        $PreparedLiteRtLmRoot = if (-not [string]::IsNullOrWhiteSpace($LiteRtLmRoot)) {
            $LiteRtLmRoot
        } else {
            Join-Path $ScriptRoot (($RuntimeContract.optionalRuntimePackaging.litertLm.vendorRoot) -replace "/", "\")
        }
        Prepare-LiteRtLmPackage -Root $PreparedLiteRtLmRoot -Abi $ABI -Incremental:$Incremental | Out-Null
    }
    $LiteRtLmConfig = Get-LiteRtLmPackageConfiguration `
        -RuntimeContract $RuntimeContract `
        -ScriptRoot $ScriptRoot `
        -Abi $ABI `
        -Enabled $EnableLiteRtLm.IsPresent `
        -ConfiguredRoot $LiteRtLmRoot

    $ResolvedBuildDir = $BUILD_DIR
    $CachePath = Join-Path $ResolvedBuildDir "CMakeCache.txt"
    $BuildNinjaPath = Join-Path $ResolvedBuildDir "build.ninja"

    $EnableVulkan = $ABI -eq "arm64-v8a"
    $AndroidPlatformLevel = if ($ABI -eq "arm64-v8a") { "android-28" } else { "android-24" }
    $AndroidApiLevelNumber = $AndroidPlatformLevel.Replace("android-", "")
    $VulkanLibraryPath = Join-Path $NDK_PATH "toolchains\llvm\prebuilt\windows-x86_64\sysroot\usr\lib\aarch64-linux-android\$AndroidApiLevelNumber\libvulkan.so"
    if ($DisableHexagon) {
        $HexagonSdkRoot = $null
        $HexagonToolsRoot = $null
        $EnableHexagon = $false
    } else {
        $HexagonSdkRoot = Resolve-HexagonSdkRoot -ConfiguredRoot $env:HEXAGON_SDK_ROOT
        $HexagonToolsRoot = Resolve-HexagonToolsRoot -SdkRoot $HexagonSdkRoot -ConfiguredRoot $env:HEXAGON_TOOLS_ROOT
        $EnableHexagon = `
            $ABI -eq "arm64-v8a" -and `
            -not [string]::IsNullOrWhiteSpace($HexagonSdkRoot) -and `
            -not [string]::IsNullOrWhiteSpace($HexagonToolsRoot) -and `
            (Test-Path $HexagonSdkRoot) -and `
            (Test-Path $HexagonToolsRoot)
    }

    Write-Host "Preparing native Android build for $ABI..."
    Write-Host "Native build stamp: $NativeBuildStamp"
    Write-Host "Runtime compatibility version: $RuntimeCompatibilityVersion"
    Write-Host "LiteRT-LM packaging enabled: $($LiteRtLmConfig.Enabled)"
    if ($LiteRtLmConfig.Enabled) {
        Write-Host "LiteRT-LM vendor root: $($LiteRtLmConfig.Root)"
        Write-Host "LiteRT-LM ABI directory: $($LiteRtLmConfig.AbiDirectory)"
        Write-Host "LiteRT-LM build contract: rerun this script with -EnableLiteRtLm whenever the app build must package LiteRT-LM for Android."
    } elseif ($ABI -eq $LiteRtLmConfig.SupportedAbi) {
        Write-Host "LiteRT-LM build contract: run .\\build_native.ps1 -ABI $ABI -EnableLiteRtLm to package LiteRT-LM into Android jniLibs for this ABI."
    }
    $ForceClean = $false
    if ($Incremental -and (Test-Path $CachePath)) {
        $CachedVulkan = Get-CMakeCacheValue -CachePath $CachePath -Key "GGML_VULKAN"
        $CachedHexagon = Get-CMakeCacheValue -CachePath $CachePath -Key "GGML_HEXAGON"
        $CachedLiteRtLm = Get-CMakeCacheValue -CachePath $CachePath -Key "MINDFLOW_ENABLE_LITERT_LM"
        $DesiredVulkan = $EnableVulkan.ToString().ToUpperInvariant()
        $DesiredHexagon = $EnableHexagon.ToString().ToUpperInvariant()
        $DesiredLiteRtLm = $LiteRtLmConfig.Enabled.ToString().ToUpperInvariant()
        $NormalizedCachedVulkan = Normalize-CMakeBool $CachedVulkan
        $NormalizedCachedHexagon = Normalize-CMakeBool $CachedHexagon
        $NormalizedCachedLiteRtLm = Normalize-CMakeBool $CachedLiteRtLm
        $NormalizedDesiredVulkan = Normalize-CMakeBool $DesiredVulkan
        $NormalizedDesiredHexagon = Normalize-CMakeBool $DesiredHexagon
        $NormalizedDesiredLiteRtLm = Normalize-CMakeBool $DesiredLiteRtLm

        if (($null -ne $NormalizedCachedVulkan -and $NormalizedCachedVulkan -ne $NormalizedDesiredVulkan) -or
            ($null -ne $NormalizedCachedHexagon -and $NormalizedCachedHexagon -ne $NormalizedDesiredHexagon) -or
            ($null -ne $NormalizedCachedLiteRtLm -and $NormalizedCachedLiteRtLm -ne $NormalizedDesiredLiteRtLm)) {
            $ForceClean = $true
            Write-Host "Detected backend configuration change (cached Vulkan=$CachedVulkan, cached Hexagon=$CachedHexagon, cached LiteRT-LM=$CachedLiteRtLm; desired Vulkan=$DesiredVulkan, desired Hexagon=$DesiredHexagon, desired LiteRT-LM=$DesiredLiteRtLm)."
            Write-Host "Cleaning incremental build directory once so CMake can regenerate native targets safely..."
        }

        if (-not $ForceClean -and (Test-Path $BuildNinjaPath)) {
            $BuildNinjaContent = Get-Content $BuildNinjaPath -Raw
            $MissingHexagonTargets = $EnableHexagon -and ($BuildNinjaContent -notmatch 'ggml-hexagon|libggml-htp-v')
            $MissingVulkanTargets = $EnableVulkan -and ($BuildNinjaContent -notmatch 'ggml-vulkan')

            if ($MissingHexagonTargets -or $MissingVulkanTargets) {
                $ForceClean = $true
                Write-Host "Existing incremental generator files do not contain all requested backend targets."
                Write-Host "Cleaning incremental build directory once so CMake can regenerate the full backend target graph..."
            }
        }
    }

    if (((-not $Incremental) -or $ForceClean) -and (Test-Path $ResolvedBuildDir)) {
        Write-Host "Cleaning old build directory $ResolvedBuildDir..."
        Remove-DirectoryRobustly -Path $ResolvedBuildDir
    }
    if (Test-Path $STAGING_JNILIBS_DIR) {
        Remove-DirectoryRobustly -Path $STAGING_JNILIBS_DIR
    }
    if (Test-Path $BACKUP_JNILIBS_DIR) {
        Remove-DirectoryRobustly -Path $BACKUP_JNILIBS_DIR
    }

    Write-Host "Using minimal PATH for Android native toolchain resolution..."
    $env:PATH = ($PreferredToolPaths | Select-Object -Unique) -join ";"

    if ($EnableVulkan) {
        if (-not (Test-Path $GLSLC_PATH)) {
            throw "glslc.exe was not found at $GLSLC_PATH"
        }
        if (-not (Test-Path $VulkanLibraryPath)) {
            throw "libvulkan.so was not found at $VulkanLibraryPath"
        }
        if (-not (Test-Path $VULKAN_INCLUDE_DIR)) {
            throw "Vulkan include directory was not found at $VULKAN_INCLUDE_DIR"
        }
        if (-not (Test-Path $VULKAN_HPP_HEADER)) {
            throw @"
The Vulkan backend requires the C++ header vulkan/vulkan.hpp, but it was not found at:
$VULKAN_HPP_HEADER

The Android NDK on this machine provides vulkan.h, but not the Vulkan-Hpp header set used by llama.cpp's Vulkan backend.
Install a Vulkan SDK/header package that provides vulkan/vulkan.hpp, or add those headers to the build environment before retrying the Vulkan build.
"@
        }
        Import-CmdEnvironment -BatchFile $VS_DEV_CMD -Arguments "-no_logo -arch=x64 -host_arch=x64"
        $MergedPathEntries = @(
            $PreferredToolPaths +
            ($env:PATH -split ";" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        )
        $env:PATH = ($MergedPathEntries | Select-Object -Unique) -join ";"
    }

    if ($EnableHexagon) {
        Write-Host "Hexagon SDK detected. The Android NPU backend will be built."
        Write-Host "HEXAGON_SDK_ROOT = $HexagonSdkRoot"
        Write-Host "HEXAGON_TOOLS_ROOT = $HexagonToolsRoot"
    } elseif ($DisableHexagon) {
        Write-Host "Hexagon backend explicitly disabled for this build."
    } else {
        Write-Host "Hexagon SDK not detected. The Android NPU backend will stay disabled in this build."
        Write-Host "Install it with native\\ai_core\\setup_android_qnn_sdk.ps1, or set HEXAGON_SDK_ROOT and HEXAGON_TOOLS_ROOT manually."
    }

    Write-Host "Configuring CMake for $ABI..."
    $CmakeArgs = @(
        "-G", "Ninja",
        "-S", $ScriptRoot,
        "-B", $ResolvedBuildDir,
        "-DANDROID_ABI=$ABI",
        "-DANDROID_PLATFORM=$AndroidPlatformLevel",
        "-DANDROID_USE_LEGACY_TOOLCHAIN_FILE=OFF",
        "-DCMAKE_TOOLCHAIN_FILE=$NDK_PATH\build\cmake\android.toolchain.cmake",
        "-DCMAKE_MAKE_PROGRAM=$NINJA_PATH",
        "-DCMAKE_BUILD_TYPE=Release",
        "-DCMAKE_C_COMPILER_CLANG_SCAN_DEPS=$SCAN_DEPS_PATH",
        "-DCMAKE_CXX_COMPILER_CLANG_SCAN_DEPS=$SCAN_DEPS_PATH",
        "-DCMAKE_AR=$LLVM_AR_PATH",
        "-DCMAKE_RANLIB=$LLVM_RANLIB_PATH",
        "-DCMAKE_NM=$LLVM_NM_PATH",
        "-DCMAKE_OBJCOPY=$LLVM_OBJCOPY_PATH",
        "-DCMAKE_STRIP=$LLVM_STRIP_PATH",
        "-DCMAKE_C_COMPILER_AR=$LLVM_AR_PATH",
        "-DCMAKE_CXX_COMPILER_AR=$LLVM_AR_PATH",
        "-DCMAKE_C_COMPILER_RANLIB=$LLVM_RANLIB_PATH",
        "-DCMAKE_CXX_COMPILER_RANLIB=$LLVM_RANLIB_PATH",
        "-DGGML_VULKAN=$($EnableVulkan.ToString().ToUpperInvariant())",
        "-DGGML_HEXAGON=$($EnableHexagon.ToString().ToUpperInvariant())",
        "-DMINDFLOW_ENABLE_LITERT_LM=$($LiteRtLmConfig.Enabled.ToString().ToUpperInvariant())",
        "-DMINDFLOW_NATIVE_BUILD_STAMP=$NativeBuildStamp",
        "-DMINDFLOW_RUNTIME_COMPATIBILITY_VERSION=$RuntimeCompatibilityVersion",
        "-DMINDFLOW_VENDORED_LITERT_LM_TAG=$VendoredLiteRtLmTag"
    )
    if ($LiteRtLmConfig.Enabled) {
        $CmakeArgs += "-DMINDFLOW_LITERT_LM_ROOT=$($LiteRtLmConfig.Root)"
    }
    if ($EnableVulkan) {
        $CmakeArgs += "-DVulkan_GLSLC_EXECUTABLE=$GLSLC_PATH"
        $CmakeArgs += "-DVulkan_LIBRARY=$VulkanLibraryPath"
        $CmakeArgs += "-DVulkan_INCLUDE_DIR=$VULKAN_INCLUDE_DIR"
        $CmakeArgs += "-DGGML_VULKAN_HPP_INCLUDE_DIR=$VULKAN_INCLUDE_DIR"
    }
    if ($EnableHexagon) {
        $CmakeArgs += "-DHEXAGON_SDK_ROOT=$HexagonSdkRoot"
        $CmakeArgs += "-DHEXAGON_TOOLS_ROOT=$HexagonToolsRoot"
    }

    $PreviousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $ConfigureLogPath = Join-Path $ResolvedBuildDir "cmake-configure.log"
    $BuildLogPath = Join-Path $ResolvedBuildDir "cmake-build.log"
    try {
        Write-Host "Writing configure log to $ConfigureLogPath"
        & $CMAKE_PATH @CmakeArgs 2>&1 | Tee-Object -FilePath $ConfigureLogPath | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) { throw "CMake configuration failed!" }

        if ($EnableVulkan) {
            Write-Host "Building Vulkan shader generator with host toolchain..."
            $ShaderBuildArgs = @("--build", $ResolvedBuildDir, "--target", "vulkan-shaders-gen", "--parallel", "1", "--verbose")
            & $CMAKE_PATH @ShaderBuildArgs 2>&1 | ForEach-Object { Write-Host $_ }
            if ($LASTEXITCODE -ne 0) { throw "Vulkan shader-generator build failed!" }

            Write-Host "Restoring clean Android toolchain environment for native library build..."
            $env:PATH = ($PreferredToolPaths | Select-Object -Unique) -join ";"
            Restore-OptionalEnvVar -Name "INCLUDE" -Value $OriginalInclude
            Restore-OptionalEnvVar -Name "LIB" -Value $OriginalLib
            Restore-OptionalEnvVar -Name "LIBPATH" -Value $OriginalLibPath
        }

        Write-Host "Building mindflow_ai for $ABI..."
        $BuildArgs = @("--build", $ResolvedBuildDir, "--verbose")
        if ($EnableVulkan) {
            Write-Host "Vulkan build detected. Limiting parallel build jobs for stability..."
            $BuildArgs += @("--parallel", "1")
        }
        Write-Host "Writing build log to $BuildLogPath"
        & $CMAKE_PATH @BuildArgs 2>&1 | Tee-Object -FilePath $BuildLogPath | ForEach-Object { Write-Host $_ }

        if ($LASTEXITCODE -ne 0) { throw "CMake build failed!" }
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
    }

    $ExpectedPackagedRuntimeDir = Join-Path $ResolvedBuildDir "expected-packaged-runtime-libs"
    if (Test-Path $ExpectedPackagedRuntimeDir) {
        Remove-DirectoryRobustly -Path $ExpectedPackagedRuntimeDir
    }

    Write-Host "Copying all native libraries to staging jniLibs/$ABI..."
    New-Item -ItemType Directory -Force -Path $STAGING_JNILIBS_DIR | Out-Null
    Get-ChildItem -Path "$ResolvedBuildDir" -Filter "*.so" -Recurse | Copy-Item -Destination $STAGING_JNILIBS_DIR -Force
    if ($LiteRtLmConfig.Enabled) {
        New-Item -ItemType Directory -Force -Path $ExpectedPackagedRuntimeDir | Out-Null
        Get-ChildItem -Path $LiteRtLmConfig.AbiDirectory -File -Filter "*.so" | ForEach-Object {
            Copy-Item -Path $_.FullName -Destination $STAGING_JNILIBS_DIR -Force
            Copy-Item -Path $_.FullName -Destination $ExpectedPackagedRuntimeDir -Force
        }
    }

    foreach ($Library in $RequiredLibraries) {
        $LibraryPath = Join-Path $STAGING_JNILIBS_DIR $Library
        if (-not (Test-Path $LibraryPath)) {
            throw "Missing required library after copy: $LibraryPath"
        }
    }
    if ($EnableVulkan) {
        $VulkanLibrary = Join-Path $STAGING_JNILIBS_DIR "libggml-vulkan.so"
        if (-not (Test-Path $VulkanLibrary)) {
            throw "Missing Vulkan runtime library after copy: $VulkanLibrary"
        }
    }
    if ($EnableHexagon) {
        $HexagonLibrary = Join-Path $STAGING_JNILIBS_DIR "libggml-hexagon.so"
        if (-not (Test-Path $HexagonLibrary)) {
            throw "Missing Hexagon runtime library after copy: $HexagonLibrary"
        }
        $HtpLibraries = Get-ChildItem -Path $STAGING_JNILIBS_DIR -Filter "libggml-htp-v*.so" -ErrorAction SilentlyContinue
        if (-not $HtpLibraries) {
            throw "Missing Hexagon HTP runtime libraries after copy."
        }
    }
    if ($LiteRtLmConfig.Enabled) {
        foreach ($Library in $LiteRtLmConfig.RequiredLibraries) {
            $LibraryPath = Join-Path $STAGING_JNILIBS_DIR $Library
            if (-not (Test-Path $LibraryPath)) {
                throw "Missing LiteRT-LM runtime library after copy: $LibraryPath"
            }
        }
    }

    if (Test-Path $JNILIBS_DIR) {
        Move-PathRobustly -Path $JNILIBS_DIR -Destination $BACKUP_JNILIBS_DIR
    }
    Move-PathRobustly -Path $STAGING_JNILIBS_DIR -Destination $JNILIBS_DIR
    if (Test-Path $BACKUP_JNILIBS_DIR) {
        Remove-DirectoryRobustly -Path $BACKUP_JNILIBS_DIR
    }

    Write-Host "Done! Native library for $ABI is now prebuilt."
}
finally {
    $env:PATH = $OriginalPath
    Restore-OptionalEnvVar -Name "ANDROID_NDK_ROOT" -Value $OriginalAndroidNdkRoot
    Restore-OptionalEnvVar -Name "ANDROID_NDK_HOME" -Value $OriginalAndroidNdkHome
    Restore-OptionalEnvVar -Name "ANDROID_NDK" -Value $OriginalAndroidNdk
    Pop-Location
}
