param (
    [string]$ABI = "arm64-v8a",
    [switch]$Incremental,
    [switch]$EnableLiteRtLm,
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
    $TOOLCHAIN_BIN,
    $SHADER_TOOLS_BIN,
    (Split-Path $CMAKE_PATH),
    (Split-Path $NINJA_PATH),
    (Join-Path $env:WINDIR "System32"),
    $env:WINDIR
)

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
    $LiteRtLmConfig = Get-LiteRtLmPackageConfiguration `
        -RuntimeContract $RuntimeContract `
        -ScriptRoot $ScriptRoot `
        -Abi $ABI `
        -Enabled $EnableLiteRtLm.IsPresent `
        -ConfiguredRoot $LiteRtLmRoot
    if ([string]::IsNullOrWhiteSpace($NativeBuildStamp)) {
        $NativeBuildStamp = $RuntimeContract.nativeBuildStamp
    }
    if ([string]::IsNullOrWhiteSpace($RuntimeCompatibilityVersion)) {
        $RuntimeCompatibilityVersion = $RuntimeContract.runtimeCompatibilityVersion
    }

    $ResolvedBuildDir = $BUILD_DIR
    $CachePath = Join-Path $ResolvedBuildDir "CMakeCache.txt"
    $BuildNinjaPath = Join-Path $ResolvedBuildDir "build.ninja"

    $EnableVulkan = $ABI -eq "arm64-v8a"
    $VulkanLibraryPath = Join-Path $NDK_PATH "toolchains\llvm\prebuilt\windows-x86_64\sysroot\usr\lib\aarch64-linux-android\24\libvulkan.so"
    $HexagonSdkRoot = Resolve-HexagonSdkRoot -ConfiguredRoot $env:HEXAGON_SDK_ROOT
    $HexagonToolsRoot = Resolve-HexagonToolsRoot -SdkRoot $HexagonSdkRoot -ConfiguredRoot $env:HEXAGON_TOOLS_ROOT
    $EnableHexagon = `
        $ABI -eq "arm64-v8a" -and `
        -not [string]::IsNullOrWhiteSpace($HexagonSdkRoot) -and `
        -not [string]::IsNullOrWhiteSpace($HexagonToolsRoot) -and `
        (Test-Path $HexagonSdkRoot) -and `
        (Test-Path $HexagonToolsRoot)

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
        "-DANDROID_PLATFORM=android-24",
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
        "-DMINDFLOW_RUNTIME_COMPATIBILITY_VERSION=$RuntimeCompatibilityVersion"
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
    Pop-Location
}
