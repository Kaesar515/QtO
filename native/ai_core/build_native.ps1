param (
    [string]$ABI = "arm64-v8a"
)

$ErrorActionPreference = "Stop"

$NDK_PATH = "C:\NoteAppProject\tools\android-sdk\ndk\28.2.13676358"
$CMAKE_PATH = "C:\Users\Ali\AppData\Local\Android\Sdk\cmake\4.1.2\bin\cmake.exe"
$NINJA_PATH = "C:\Users\Ali\AppData\Local\Android\Sdk\cmake\4.1.2\bin\ninja.exe"

$BUILD_DIR = "build-android-$ABI"
$JNILIBS_DIR = "..\..\android\app\src\main\jniLibs\$ABI"

Write-Host "Cleaning old build and jniLibs for $ABI..."
if (Test-Path $BUILD_DIR) { Remove-Item -Recurse -Force $BUILD_DIR }
# We keep existing jniLibs but replace the specific ABI folder
if (Test-Path $JNILIBS_DIR) { Remove-Item -Recurse -Force $JNILIBS_DIR }

Write-Host "Configuring CMake for $ABI..."
& $CMAKE_PATH -G "Ninja" -B $BUILD_DIR `
    -DANDROID_ABI="$ABI" `
    -DANDROID_PLATFORM=android-24 `
    -DANDROID_USE_LEGACY_TOOLCHAIN_FILE=OFF `
    -DCMAKE_TOOLCHAIN_FILE="$NDK_PATH\build\cmake\android.toolchain.cmake" `
    -DCMAKE_MAKE_PROGRAM="$NINJA_PATH" `
    -DCMAKE_BUILD_TYPE=Release

if ($LASTEXITCODE -ne 0) { throw "CMake configuration failed!" }

Write-Host "Building mindflow_ai for $ABI..."
& $CMAKE_PATH --build $BUILD_DIR

if ($LASTEXITCODE -ne 0) { throw "CMake build failed!" }

Write-Host "Copying libmindflow_ai.so to jniLibs/$ABI..."
New-Item -ItemType Directory -Force -Path $JNILIBS_DIR | Out-Null
Copy-Item "$BUILD_DIR\libmindflow_ai.so" -Destination $JNILIBS_DIR

Write-Host "Done! Native library for $ABI is now prebuilt."
