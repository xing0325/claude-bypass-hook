# scripts/install.ps1
#
# Install the Claude Code bypass hook into ~/.claude/hooks/.
# Run from the repo root:
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -Force
#
# What it does:
#  1. Copy auto-approve.ps1 + bypass.cmd into %USERPROFILE%\.claude\hooks\
#  2. Create the .bypass-on sentinel file (bypass starts ON)
#  3. Either auto-register the hook in settings.json (if no hooks block yet)
#     OR print a snippet you should paste yourself.
#
# Options:
#   -Force   Overwrite existing hook files without confirmation. Use for
#            unattended re-installs or upgrades.

param(
    [switch]$Force
)

$ErrorActionPreference = "Stop"

# ---- paths --------------------------------------------------------------

$repoRoot     = (Resolve-Path "$PSScriptRoot\..").Path
$srcHooksDir  = Join-Path $repoRoot "hooks"

$claudeDir    = Join-Path $env:USERPROFILE ".claude"
$hooksDir     = Join-Path $claudeDir "hooks"
$settingsPath = Join-Path $claudeDir "settings.json"

$targetHook   = Join-Path $hooksDir "auto-approve.ps1"
$targetCmd    = Join-Path $hooksDir "bypass.cmd"
$sentinelPath = Join-Path $hooksDir ".bypass-on"

Write-Host ""
Write-Host "  Claude home : $claudeDir"
Write-Host "  Hooks dir   : $hooksDir"
Write-Host ""

# ---- 1. ensure dirs -----------------------------------------------------

New-Item -Path $hooksDir -ItemType Directory -Force | Out-Null

# ---- 2. copy scripts (with overwrite confirmation) ----------------------

function Install-File {
    param([string]$src, [string]$dst, [string]$label)
    if (Test-Path $dst) {
        $existing = (Get-FileHash $dst).Hash
        $bundled  = (Get-FileHash $src).Hash
        if ($existing -eq $bundled) {
            Write-Host "  [skip] $label already up to date"
            return
        }
        Write-Host "  [!]  $label exists and differs from bundled version" -ForegroundColor Yellow
        if ($Force) {
            Write-Host "       -Force flag set, overwriting." -ForegroundColor Yellow
        } else {
            $resp = Read-Host "       Overwrite? (y/N)"
            if ($resp -ne "y") {
                Write-Host "       Skipped." -ForegroundColor Yellow
                return
            }
        }
    }
    Copy-Item $src $dst -Force
    Write-Host "  [ok]  installed $label -> $dst" -ForegroundColor Green
}

Install-File (Join-Path $srcHooksDir "auto-approve.ps1") $targetHook "auto-approve.ps1"
Install-File (Join-Path $srcHooksDir "bypass.cmd")       $targetCmd  "bypass.cmd"

# ---- 3. create sentinel (start in bypass ON) ----------------------------

if (Test-Path $sentinelPath) {
    Write-Host "  [skip] sentinel already exists (bypass currently ON)"
} else {
    New-Item -Path $sentinelPath -ItemType File -Force | Out-Null
    Write-Host "  [ok]  created sentinel (bypass ON) -> $sentinelPath" -ForegroundColor Green
}

# ---- 4. wire into settings.json -----------------------------------------

$hookCmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$targetHook`""
$newHookEntry = [ordered]@{
    matcher = ".*"
    hooks = @(
        [ordered]@{
            type    = "command"
            command = $hookCmd
        }
    )
}

if (-not (Test-Path $settingsPath)) {
    Write-Host ""
    Write-Host "  Creating new settings.json..."
    $settings = [ordered]@{
        hooks = [ordered]@{
            PreToolUse = @($newHookEntry)
        }
    }
    $settings | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $settingsPath -Encoding utf8
    Write-Host "  [ok]  wrote $settingsPath" -ForegroundColor Green
} else {
    $settingsText = Get-Content $settingsPath -Raw
    $settings = $settingsText | ConvertFrom-Json
    $hasHooks = $settings.PSObject.Properties.Match('hooks').Count -gt 0
    $hasPreToolUse = $hasHooks -and ($settings.hooks.PSObject.Properties.Match('PreToolUse').Count -gt 0)

    if (-not $hasPreToolUse) {
        # Safe: add a hooks block since there isn't one
        if (-not $hasHooks) {
            $settings | Add-Member -NotePropertyName 'hooks' -NotePropertyValue ([PSCustomObject]@{}) -Force
        }
        $settings.hooks | Add-Member -NotePropertyName 'PreToolUse' -NotePropertyValue @($newHookEntry) -Force
        $settings | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $settingsPath -Encoding utf8
        Write-Host "  [ok]  merged PreToolUse into existing settings.json" -ForegroundColor Green
    } else {
        # User already has PreToolUse hooks — don't risk corrupting their setup
        Write-Host ""
        Write-Host "  [!]  Your settings.json already has a PreToolUse hooks block." -ForegroundColor Yellow
        Write-Host "       I will NOT modify it automatically (don't want to clobber your other hooks)."
        Write-Host "       Open $settingsPath and add this entry to the PreToolUse array:" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "       --- BEGIN SNIPPET --- (copy this into hooks.PreToolUse[]) ---" -ForegroundColor Cyan
        Write-Host ($newHookEntry | ConvertTo-Json -Depth 6) -ForegroundColor Cyan
        Write-Host "       --- END SNIPPET ---" -ForegroundColor Cyan
        Write-Host ""
    }
}

# ---- 5. done ------------------------------------------------------------

Write-Host ""
Write-Host "  ============================================================"
Write-Host "  Done." -ForegroundColor Green
Write-Host ""
Write-Host "  Next:"
Write-Host "    1. Restart Claude Code Desktop (Quit fully + reopen)."
Write-Host "    2. Bypass is ON. Test by running any tool — it should not prompt."
Write-Host "    3. To toggle OFF, double-click: $targetCmd"
Write-Host "    4. Optional visual toggle: install the bypass-pet desktop pet"
Write-Host "       https://github.com/xing0325/bypass-pet"
Write-Host "  ============================================================"
Write-Host ""
