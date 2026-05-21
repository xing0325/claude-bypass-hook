# scripts/uninstall.ps1
#
# Removes the bypass hook files and the sentinel. Does NOT modify settings.json
# (that requires manual cleanup so we don't accidentally clobber other hooks).
#
# Run:
#   powershell -ExecutionPolicy Bypass -File scripts\uninstall.ps1

$ErrorActionPreference = "SilentlyContinue"

$hooksDir = Join-Path $env:USERPROFILE ".claude\hooks"
$targets = @(
    "auto-approve.ps1",
    "bypass.cmd",
    ".bypass-on",
    "auto-approve.log",
    "auto-approve-debug.log"
)

Write-Host ""
foreach ($name in $targets) {
    $p = Join-Path $hooksDir $name
    if (Test-Path $p) {
        Remove-Item $p -Force
        Write-Host "  [ok] removed $p" -ForegroundColor Green
    } else {
        Write-Host "  [skip] $p does not exist"
    }
}

Write-Host ""
Write-Host "  Hook files removed."
Write-Host ""
Write-Host "  IMPORTANT: settings.json is NOT touched. Open it yourself"
Write-Host "             and delete the PreToolUse entry that calls"
Write-Host "             auto-approve.ps1 if you want the hook fully gone:"
Write-Host ""
Write-Host "             $(Join-Path $env:USERPROFILE '.claude\settings.json')"
Write-Host ""
