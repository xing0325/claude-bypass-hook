# claude-bypass-hook

A PreToolUse hook that makes Claude Code Desktop's bypass-permissions mode actually work on systems where [Issue #29026](https://github.com/anthropics/claude-code/issues/29026) and [Issue #38148](https://github.com/anthropics/claude-code/issues/38148) cause `settings.json`'s `permissions.allow` and `defaultMode: bypassPermissions` to be silently ignored.

**The trick**: a sentinel file (`~/.claude/hooks/.bypass-on`) controls whether the hook auto-approves every tool call. The hook itself just checks for the file. Toggle the file → toggle bypass.

- **Sentinel exists** → hook returns `{"permissionDecision": "allow"}` for every PreToolUse → no prompts (mimics `--dangerously-skip-permissions`)
- **Sentinel missing** → hook stays out of the way → normal permission flow

⚠️ **This is functionally equivalent to `--dangerously-skip-permissions`**. The hook lets the model run `rm -rf`, push commits, install packages, send network requests — all without asking. Use only in sandboxed/disposable environments where you understand the risk. Anthropic's built-in safety circuit-breakers (e.g. `rm -rf /`, `rm -rf ~`) still apply.

## Why this exists

Claude Code Desktop has shipped multiple regressions where `settings.json` permission entries silently fail. Users on those builds either click "Allow" hundreds of times per session or give up on Claude Code Desktop entirely. The PreToolUse hook mechanism is honored even when the static permission entries aren't, so a hook-based approval works.

Reported issues:
- [#29026 — Desktop ignores `permissions.allow` and `defaultMode: bypassPermissions`](https://github.com/anthropics/claude-code/issues/29026)
- [#38148 — Desktop Code tab ignores bypass permissions mode](https://github.com/anthropics/claude-code/issues/38148)
- [#55095 — Bypass permissions mode no longer appears in session UI](https://github.com/anthropics/claude-code/issues/55095)

When Anthropic fixes the underlying bug, you can `scripts\uninstall.ps1` this hook and use the official mode again. No state is lost.

## Requirements

- Windows 10/11 (this hook is PowerShell-based; for macOS/Linux a bash version would be needed — PRs welcome)
- Claude Code Desktop installed
- PowerShell ≥ 5.1 (ships with Windows)

## Install

Clone the repo, then run the installer:

```powershell
git clone https://github.com/xing0325/claude-bypass-hook.git
cd claude-bypass-hook
powershell -ExecutionPolicy Bypass -File scripts\install.ps1
```

What the installer does:
1. Copies `hooks/auto-approve.ps1` and `hooks/bypass.cmd` to `%USERPROFILE%\.claude\hooks\`
2. Creates the `.bypass-on` sentinel (bypass starts **ON**)
3. Wires the hook into `%USERPROFILE%\.claude\settings.json`. If you already have a `PreToolUse` hooks block, it prints a snippet for you to merge manually (won't clobber your existing hooks).

Then **fully quit and reopen Claude Code Desktop** (system tray → Quit, not just close window). New `settings.json` hook entries are picked up only at launch.

## Toggle bypass on / off

| How | Effect |
|---|---|
| Double-click `%USERPROFILE%\.claude\hooks\bypass.cmd` | Flips sentinel; shows current state in a console window |
| PowerShell: `New-Item $env:USERPROFILE\.claude\hooks\.bypass-on -Force` | ON |
| PowerShell: `Remove-Item $env:USERPROFILE\.claude\hooks\.bypass-on` | OFF |
| Visual: install [bypass-pet](https://github.com/xing0325/bypass-pet) | Click a pet on your desktop to toggle |

You do **not** need to restart Claude Code Desktop when toggling (the hook re-reads the sentinel on every tool call). You only restart when installing the hook for the first time.

## What can't be bypassed (by design)

These still prompt regardless of the hook:

| Tool / event | Why |
|---|---|
| `AskUserQuestion`, `ExitPlanMode` | The whole point of these tools is to get your input |
| `rm -rf /`, `rm -rf ~` and other filesystem-root deletes | Anthropic safety circuit-breakers — hook can't override |
| First-time MCP server connection approval | MCP-level permission, not a tool call |

If something else seems to bypass-resist, see "Debugging".

## Debugging

The hook writes two logs in `%USERPROFILE%\.claude\hooks\`:

| File | What's in it |
|---|---|
| `auto-approve.log` | One line per `ALLOW`, grep-friendly: `2026-05-20 20:28:07  ALLOW  Bash` |
| `auto-approve-debug.log` | Every invocation, including defers / parse errors / missing-sentinel events — used when you got prompted but shouldn't have |

When you get prompted unexpectedly, immediately check the last few lines:

```powershell
Get-Content $env:USERPROFILE\.claude\hooks\auto-approve-debug.log -Tail 5
```

Possible findings:

| Line | Meaning |
|---|---|
| `ALLOW Bash` (or whatever tool you ran) | Hook approved; Desktop UI ignored it → real bug, report it |
| `DEFER  sentinel missing` | You're in OFF mode — toggle ON |
| `DEFER-BAD-JSON  parse error: ...` | Claude Code sent a payload the hook can't parse — file a bug here with the raw line |
| `DEFER-EMPTY-STDIN  no payload to evaluate` | Same as above |
| No entry for the time of your prompt | Hook wasn't invoked at all for that tool call — uncommon; possibly a matcher gap |

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File scripts\uninstall.ps1
```

Removes the hook scripts, sentinel, and logs. **Does not** touch `settings.json` — you remove the PreToolUse entry there yourself (the installer's last log message reminds you which one).

## Repo layout

```
claude-bypass-hook/
├── README.md                # you are here
├── hooks/
│   ├── auto-approve.ps1     # the actual PreToolUse hook (paths from $env:USERPROFILE)
│   └── bypass.cmd           # double-clickable ON/OFF toggle
└── scripts/
    ├── install.ps1          # copy files + register hook + create sentinel
    └── uninstall.ps1        # remove files + leave settings.json for manual cleanup
```

## Related

- [bypass-pet](https://github.com/xing0325/bypass-pet) — pixel desktop pet that visualizes bypass state and toggles it on click. Sits on top of this hook.

## License

Personal-use utility. No license declared. If you find it useful and want to redistribute / fork, open an issue and we'll add a real license.
