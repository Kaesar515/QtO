param (
    [string]$ABI = "arm64-v8a"
)

$ErrorActionPreference = "Stop"

$NDK_PATH = "C:\NoteAppProject\tools\android-sdk\ndk\28.2.13676358"
$CMAKE_PATH = "C:\Users\Ali\AppData\Local\Android\Sdk\cmake\4.1.2\bin\cmake.exe"
$NINJA_PATH = "C:\Users\Ali\AppData\Local\Android\Sdk\cmake\4.1.2\bin\ninja.exe"
$TOOLCHAIN_BIN = Join-Path $NDK_PATH "toolchains\llvm\prebuilt\windows-x86_64\bin"
$SCAN_DEPS_PATH = Join-Path $TOOLCHAIN_BIN "clang-scan-deps.exe"
$LLVM_AR_PATH = Join-Path $TOOLCHAIN_BIN "llvm-ar.exe"
$LLVM_RANLIB_PATH = Join-Path $TOOLCHAIN_BIN "llvm-ranlib.exe"
$LLVM_NM_PATH = Join-Path $TOOLCHAIN_BIN "llvm-nm.exe"
$LLVM_OBJCOPY_PATH = Join-Path $TOOLCHAIN_BIN "llvm-objcopy.exe"
$LLVM_STRIP_PATH = Join-Path $TOOLCHAIN_BIN "llvm-strip.exe"

$BUILD_DIR = "build-android-$ABI"
$JNILIBS_DIR = "..\..\android\app\src\main\jniLibs\$ABI"
$RequiredLibraries = @(
    "libmindflow_ai.so",
    "libllama.so",
    "libggml.so",
    "libggml-cpu.so",
    "libggml-base.so"
)

Write-Host "Cleaning old build and jniLibs for $ABI..."
if (Test-Path $BUILD_DIR) { Remove-Item -Recurse -Force $BUILD_DIR }
# We keep existing jniLibs but replace the specific ABI folder
if (Test-Path $JNILIBS_DIR) { Remove-Item -Recurse -Force $JNILIBS_DIR }

Write-Host "Using minimal PATH for Android native toolchain resolution..."
$env:PATH = @(
    $TOOLCHAIN_BIN,
    (Split-Path $CMAKE_PATH),
    (Split-Path $NINJA_PATH),
    (Join-Path $env:WINDIR "System32"),
    $env:WINDIR
) -join ";"

Write-Host "Configuring CMake for $ABI..."
& $CMAKE_PATH -G "Ninja" -B $BUILD_DIR `
    -DANDROID_ABI="$ABI" `
    -DANDROID_PLATFORM=android-24 `
    -DANDROID_USE_LEGACY_TOOLCHAIN_FILE=OFF `
    -DCMAKE_TOOLCHAIN_FILE="$NDK_PATH\build\cmake\android.toolchain.cmake" `
    -DCMAKE_MAKE_PROGRAM="$NINJA_PATH" `
    -DCMAKE_BUILD_TYPE=Release `
    -DCMAKE_C_COMPILER_CLANG_SCAN_DEPS="$SCAN_DEPS_PATH" `
    -DCMAKE_CXX_COMPILER_CLANG_SCAN_DEPS="$SCAN_DEPS_PATH" `
    -DCMAKE_AR="$LLVM_AR_PATH" `
    -DCMAKE_RANLIB="$LLVM_RANLIB_PATH" `
    -DCMAKE_NM="$LLVM_NM_PATH" `
    -DCMAKE_OBJCOPY="$LLVM_OBJCOPY_PATH" `
    -DCMAKE_STRIP="$LLVM_STRIP_PATH" `
    -DCMAKE_C_COMPILER_AR="$LLVM_AR_PATH" `
    -DCMAKE_CXX_COMPILER_AR="$LLVM_AR_PATH" `
    -DCMAKE_C_COMPILER_RANLIB="$LLVM_RANLIB_PATH" `
    -DCMAKE_CXX_COMPILER_RANLIB="$LLVM_RANLIB_PATH"

if ($LASTEXITCODE -ne 0) { throw "CMake configuration failed!" }

Write-Host "Building mindflow_ai for $ABI..."
& $CMAKE_PATH --build $BUILD_DIR

if ($LASTEXITCODE -ne 0) { throw "CMake build failed!" }

Write-Host "Copying all native libraries to jniLibs/$ABI..."
New-Item -ItemType Directory -Force -Path $JNILIBS_DIR | Out-Null
Get-ChildItem -Path "$BUILD_DIR" -Filter "*.so" -Recurse | Copy-Item -Destination $JNILIBS_DIR -Force

foreach ($Library in $RequiredLibraries) {
    $LibraryPath = Join-Path $JNILIBS_DIR $Library
    if (-not (Test-Path $LibraryPath)) {
        throw "Missing required library after copy: $LibraryPath"
    }
}

Write-Host "Done! Native library for $ABI is now prebuilt."
