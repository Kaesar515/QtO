param()

$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$VendorSetupScript = Join-Path $ScriptRoot "third_party\llama.cpp\scripts\snapdragon\windows\setup-build.ps1"

if (-not (Test-Path $VendorSetupScript)) {
    throw "Snapdragon SDK setup script not found: $VendorSetupScript"
}

Write-Host "Starting Qualcomm Hexagon / QNN SDK setup for Android NPU work..."
Write-Host "This will use the vendored Snapdragon setup script to install the required Qualcomm SDKs under C:\Qualcomm."
Write-Host ""

& powershell -NoProfile -ExecutionPolicy Bypass -File $VendorSetupScript

Write-Host ""
Write-Host "Qualcomm SDK setup finished."
Write-Host "Next step:"
Write-Host "  1. Open a fresh PowerShell window so the new environment variables are visible."
Write-Host "  2. Run the native Android build:"
Write-Host "     Set-Location C:\NoteAppProject\native\ai_core"
Write-Host "     .\build_native.ps1 -ABI arm64-v8a -Incremental"
