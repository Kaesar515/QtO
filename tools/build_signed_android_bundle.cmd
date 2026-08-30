@echo off
setlocal

echo QtO secure signed Android App Bundle builder
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_signed_android_bundle.ps1"
set "BUILD_RESULT=%ERRORLEVEL%"

echo.
if not "%BUILD_RESULT%"=="0" (
    echo QtO signed AAB build failed. Read the error above and tell Codex only the error text.
) else (
    echo QtO signed AAB build completed successfully.
)

echo No password was saved by this helper.
pause
exit /b %BUILD_RESULT%
