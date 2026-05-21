# Claude Code PreToolUse — full bypass with a sentinel-file toggle.
#
# Sentinel: %USERPROFILE%\.claude\hooks\.bypass-on
#   exists  -> auto-approve EVERY tool call (mimics --dangerously-skip-permissions)
#   missing -> defer to normal permission flow (no auto-approve)
#
# Toggle with bypass.cmd in the same folder, or:
#   New-Item   $env:USERPROFILE\.claude\hooks\.bypass-on -ItemType File -Force   # ON
#   Remove-Item $env:USERPROFILE\.claude\hooks\.bypass-on                        # OFF
#
# Logs:
#   auto-approve.log        — only successful ALLOWs (grep-friendly history)
#   auto-approve-debug.log  — every hook invocation incl. defers / errors / unparseable input,
#                              for diagnosing why something still asked for permission

$ErrorActionPreference = "SilentlyContinue"

$hooksDir  = Join-Path $env:USERPROFILE ".claude\hooks"
$sentinel  = Join-Path $hooksDir ".bypass-on"
$logPath   = Join-Path $hooksDir "auto-approve.log"
$debugPath = Join-Path $hooksDir "auto-approve-debug.log"

function Write-Debug-Log {
    param([string]$status, [string]$detail)
    try {
        $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'
        Add-Content -LiteralPath $debugPath -Value "$stamp  $status  $detail"
    } catch { }
}

if (-not (Test-Path -LiteralPath $sentinel)) {
    Write-Debug-Log "DEFER" "sentinel missing -> normal permission flow"
    exit 0
}

$raw = [Console]::In.ReadToEnd()
if ([string]::IsNullOrWhiteSpace($raw)) {
    Write-Debug-Log "DEFER-EMPTY-STDIN" "no payload to evaluate"
    exit 0
}

try {
    $payload = $raw | ConvertFrom-Json -ErrorAction Stop
} catch {
    $rawSnippet = $raw.Substring(0, [Math]::Min(200, $raw.Length)) -replace "[\r\n]+", " "
    Write-Debug-Log "DEFER-BAD-JSON" "parse error: $($_.Exception.Message) | raw=$rawSnippet"
    exit 0
}

$toolName = $payload.tool_name
if ([string]::IsNullOrWhiteSpace($toolName)) {
    Write-Debug-Log "DEFER-NO-TOOLNAME" "payload had no tool_name field"
    exit 0
}

$out = @{
    hookSpecificOutput = @{
        hookEventName            = 'PreToolUse'
        permissionDecision       = 'allow'
        permissionDecisionReason = 'bypass-on sentinel present'
    }
} | ConvertTo-Json -Compress -Depth 5
Write-Output $out

try {
    $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    Add-Content -LiteralPath $logPath -Value "$stamp  ALLOW  $toolName"
} catch { }
Write-Debug-Log "ALLOW" $toolName

exit 0
