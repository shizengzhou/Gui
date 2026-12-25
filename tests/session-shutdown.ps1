<#

.SYNOPSIS

    Simulates a Windows shutdown / restart and checks that the session is saved.


.DESCRIPTION

    Windows does not close windows on shutdown the way clicking X does: it sends
    WM_QUERYENDSESSION and WM_ENDSESSION to every top-level window and then terminates the
    process, so Window.Closed (which used to be the last save) never runs. This script drives
    that exact message sequence with SendMessageTimeout against a scratch Gui window's own
    HWND - no real shutdown happens and no broadcast reaches other windows.

    Session files live at Environment.GetFolderPath(ApplicationData), which ignores an
    overridden APPDATA environment variable on Windows. The script therefore backs up the
    real %APPDATA%\gui\window-state.json and session\ directory before running and restores
    them in a finally block. Only TEMP (for the log file) is redirected per scenario, and IPC
    is never used, so an open Gui instance can stay running.

    Scenarios:

      confirmed     WM_QUERYENDSESSION then WM_ENDSESSION(wParam=1) -> saves window-state.json
                    and pane .snap files, writes an "end-session: saved" log line, and the
                    window itself stays open (Windows, not the app, ends it afterwards).
      cancelled     WM_QUERYENDSESSION then WM_ENDSESSION(wParam=0) -> nothing is saved.
      no-save       confirmed shutdown with --no-session-save -> nothing is saved.

    Exit code 0 when every scenario passes, 1 otherwise.
#>
[CmdletBinding()]
param(
    [string]$Exe = '',
    [int]$TimeoutSeconds = 25
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $repo 'Gui/Gui/bin/x64/Debug/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if (-not (Test-Path $Exe)) {
    throw "Gui.exe not found at $Exe; build with 'dotnet build Gui/Gui/Gui.csproj -p:Platform=x64' or pass -Exe"
}

if (-not ('SessionShutdownNative' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;

public static class SessionShutdownNative
{
    [DllImport("user32.dll", SetLastError = true)]
    public static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint message, IntPtr wParam,
        IntPtr lParam, uint flags, uint timeoutMs, out IntPtr result);
}
'@
}

# winuser.h message numbers (external to the app's constants).
$WM_QUERYENDSESSION = [uint32]0x0011
$WM_ENDSESSION = [uint32]0x0016
$SMTO_ABORTIFHUNG = [uint32]0x0002

function Send-EndSessionMessages([IntPtr]$hwnd, [IntPtr]$endWParam) {
    $out = [IntPtr]::Zero
    $r1 = [SessionShutdownNative]::SendMessageTimeout($hwnd, $WM_QUERYENDSESSION,
        [IntPtr]::Zero, [IntPtr]::Zero, $SMTO_ABORTIFHUNG, 15000, [ref]$out)
    if ($r1 -eq [IntPtr]::Zero) {
        throw "SendMessageTimeout(WM_QUERYENDSESSION) failed or timed out"
    }
    $out = [IntPtr]::Zero
    $r2 = [SessionShutdownNative]::SendMessageTimeout($hwnd, $WM_ENDSESSION,
        $endWParam, [IntPtr]::Zero, $SMTO_ABORTIFHUNG, 15000, [ref]$out)
    if ($r2 -eq [IntPtr]::Zero) {
        throw "SendMessageTimeout(WM_ENDSESSION) failed or timed out"
    }
}

function Wait-ForWindowHandle([int]$processId) {
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $p = Get-Process -Id $processId -ErrorAction SilentlyContinue
        if ($null -eq $p) { throw "Gui process exited before its window appeared" }
        if ($p.MainWindowHandle -ne [IntPtr]::Zero) {
            # Let the shell start and paint its prompt before the simulated shutdown.
            Start-Sleep -Seconds 4
            $p.Refresh()
            if (-not $p.HasExited) { return $p.MainWindowHandle }
        }
        Start-Sleep -Milliseconds 300
    }
    throw "timed out waiting for the Gui window handle"
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('gui-session-end-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $work -Force | Out-Null

# Back up the real session files: StateFile()/SessionDirectory() resolve via the OS known
# folder, so overriding the child's APPDATA does not move them.
$realGui = Join-Path $env:APPDATA 'gui'
$realState = Join-Path $realGui 'window-state.json'
$realSession = Join-Path $realGui 'session'
$backup = Join-Path $work 'backup'
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$hadState = Test-Path $realState
if ($hadState) { Copy-Item $realState (Join-Path $backup 'window-state.json') -Force }
$hadSession = Test-Path $realSession
if ($hadSession) { Copy-Item $realSession (Join-Path $backup 'session') -Recurse -Force }

$scenarios = @(
    @{ Name = 'confirmed'; EndWParam = [IntPtr]1; ExtraArgs = @(); ShouldSave = $true },
    @{ Name = 'cancelled'; EndWParam = [IntPtr]0; ExtraArgs = @(); ShouldSave = $false },
    @{ Name = 'no-save';   EndWParam = [IntPtr]1; ExtraArgs = @('--no-session-save'); ShouldSave = $false }
)

$results = @()
try {
    foreach ($scenario in $scenarios) {
        $status = 'FAIL'
        $detail = ''
        $dir = Join-Path $work $scenario.Name
        $tempDir = Join-Path $dir 'temp'
        New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

        # Each scenario starts without a saved session file so a fresh window is opened.
        Remove-Item $realState -Force -ErrorAction SilentlyContinue

        $saved = @{ TEMP = $env:TEMP; TMP = $env:TMP }
        $env:TEMP = $tempDir
        $env:TMP = $tempDir
        try {
            $process = Start-Process -FilePath $Exe -PassThru -ArgumentList $scenario.ExtraArgs
        } finally {
            $env:TEMP = $saved.TEMP
            $env:TMP = $saved.TMP
        }

        try {
            $hwnd = Wait-ForWindowHandle $process.Id
            $logFile = Join-Path $tempDir 'gui-startup.log'
            $logOffset = 0
            if (Test-Path $logFile) { $logOffset = (Get-Item $logFile).Length }
            $startTime = Get-Date

            Send-EndSessionMessages $hwnd $scenario.EndWParam
            Start-Sleep -Milliseconds 500
            $process.Refresh()
            $stillAlive = -not $process.HasExited

            $savedJson = $false
            if (Test-Path $realState) {
                $savedJson = (Get-Item $realState).LastWriteTime -ge $startTime.AddSeconds(-2)
            }
            $snaps = @(Get-ChildItem $realSession -Filter '*.snap' -ErrorAction SilentlyContinue).Count
            $tail = ''
            if (Test-Path $logFile) {
                $fs = [IO.File]::Open($logFile, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
                try {
                    $fs.Seek($logOffset, [IO.SeekOrigin]::Begin) | Out-Null
                    $reader = New-Object IO.StreamReader($fs)
                    try { $tail = $reader.ReadToEnd() } finally { $reader.Dispose() }
                } finally {
                    $fs.Dispose()
                }
            }
            $savedLog = $tail -match 'end-session: saved'

            if ($scenario.ShouldSave) {
                if ($savedJson -and $snaps -gt 0 -and $savedLog -and $stillAlive) {
                    $status = 'ok'
                    $detail = "saved window-state.json and $snaps snapshot file(s) without closing the window"
                } else {
                    $detail = "json=$savedJson snaps=$snaps log=$savedLog alive=$stillAlive"
                }
            } else {
                if (-not $savedJson -and -not $savedLog) {
                    $status = 'ok'
                    $detail = "correctly skipped saving"
                } else {
                    $detail = "unexpectedly saved: json=$savedJson log=$savedLog"
                }
            }
        } catch {
            $detail = $_.Exception.Message
        } finally {
            if ($null -ne $process) {
                $alive = Get-Process -Id $process.Id -ErrorAction SilentlyContinue
                if ($null -ne $alive) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
            }
            Start-Sleep -Milliseconds 300
        }

        $results += [pscustomobject]@{ scenario = $scenario.Name; result = $status; detail = $detail }
        Write-Host ("{0,-12} {1,-4} {2}" -f $scenario.Name, $status, $detail)
    }
} finally {
    # Restore the user's own session files exactly as they were before the run.
    Remove-Item $realState -Force -ErrorAction SilentlyContinue
    if (Test-Path (Join-Path $backup 'window-state.json')) {
        Copy-Item (Join-Path $backup 'window-state.json') $realState -Force
    }
    if (Test-Path $realSession) { Remove-Item $realSession -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path (Join-Path $backup 'session')) {
        Copy-Item (Join-Path $backup 'session') $realSession -Recurse -Force
    }
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}

$failed = @($results | Where-Object { $_.result -ne 'ok' }).Count
if ($failed -gt 0) {
    Write-Host "FAIL: $failed scenario(s) failed"
    exit 1
}
Write-Host 'PASS: shutdown saves the session and cancelled or opted-out shutdowns do not'
exit 0
