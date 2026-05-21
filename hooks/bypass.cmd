@echo off
chcp 65001 >nul
setlocal
set "SENTINEL=%USERPROFILE%\.claude\hooks\.bypass-on"

if exist "%SENTINEL%" (
    del "%SENTINEL%"
    echo.
    echo   Claude Code bypass: [ OFF ]
    echo   Hook will defer to normal permission flow.
) else (
    type nul > "%SENTINEL%"
    echo.
    echo   Claude Code bypass: [ ON ]
    echo   All tool calls will be auto-approved.
    echo   WARNING: This mimics --dangerously-skip-permissions.
)
echo.
echo   Note: restart Claude Code Desktop for hook config changes;
echo         toggling this file alone takes effect on the NEXT tool call.
echo.
pause
endlocal
