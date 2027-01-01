<#
.SYNOPSIS
    Enter activates the close-confirmation dialog and closes the window.

.DESCRIPTION
    "confirm-close-surface = always" makes every window close ask first. The prompt is a
    ContentDialog whose default button is "Close". The window-level PreviewKeyDown handler
    used to treat Enter as terminal input and mark it handled, so the dialog's default button
    never saw the key and the window stayed open. This drives the real dialog through UI
    Automation, sends Enter with SendInput and checks the window actually closes.

    Exit code 0 when Enter closes the window, 1 otherwise.

.EXAMPLE
    ./tests/close-dialog-enter.ps1

.EXAMPLE
    ./tests/close-dialog-enter.ps1 -Exe 'D:\Programs\Gui\Gui.exe'
#>
[CmdletBinding()]
param(
    [string]$Exe = '',
    [int]$TimeoutSeconds = 20,
    [switch]$KeepArtifacts
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $repo 'windows/Gui/bin/x64/Debug/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if (-not (Test-Path $Exe)) {
    throw "Gui.exe not found at $Exe; build it or pass -Exe"
}

$others = @(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($Exe)) -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path -ne $Exe })
if ($others.Count -gt 0) {
    throw "another Gui is running (PID $($others.Id -join ', ')); close it first"
}

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
if ('CloseDialogNative' -as [type]) {
    # Add-Type cannot replace a type once it is in this session's AppDomain. If an earlier
    # version of this script was run in the same PowerShell window, its stale definition is
    # still what the calls below resolve to. Fail with a clear reason instead of a misleading
    # "method not found".
    if (-not [CloseDialogNative].GetMethod('Focus')) {
        throw 'This PowerShell session cached an older CloseDialogNative type. Open a new PowerShell window and rerun the script.'
    }
} else {
Add-Type @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class CloseDialogNative
{
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr l);
    public static IntPtr[] Children(IntPtr parent)
    {
        var list = new List<IntPtr>();
        EnumChildWindows(parent, (h, l) => { list.Add(h); return true; }, IntPtr.Zero);
        return list.ToArray();
    }

    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint from, uint to, bool attach);

    // Windows only lets the foreground thread change the foreground window. The launcher is
    // a separate process, so borrow the GUI thread to make the window (and its dialog) the
    // one SendInput's keys actually go to.
    public static void Focus(IntPtr hwnd)
    {
        uint guiThread = GetWindowThreadProcessId(hwnd, out _);
        uint myThread = GetCurrentThreadId();
        bool attached = guiThread != 0 && guiThread != myThread && AttachThreadInput(myThread, guiThread, true);
        SetForegroundWindow(hwnd);
        if (attached) AttachThreadInput(myThread, guiThread, false);
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    // The union must be as large as MOUSEINPUT (32 bytes on x64): SendInput checks cbSize and
    // silently drops the event if INPUT is only the size of KEYBDINPUT.
    [StructLayout(LayoutKind.Explicit)]
    public struct INPUTUNION
    {
        [FieldOffset(0)] public KEYBDINPUT ki;
        [FieldOffset(0)] public MOUSEINPUT mi;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT { public uint type; public INPUTUNION u; }
    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint count, INPUT[] inputs, int size);

    public static uint Key(byte vk, bool up)
    {
        var input = new INPUT { type = 1 };
        input.u.ki.wVk = vk;
        input.u.ki.dwFlags = up ? 2u : 0u;
        return SendInput(1, new[] { input }, Marshal.SizeOf(typeof(INPUT)));
    }

}
'@
}

$work = Join-Path $env:TEMP ('gui-closedialog-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$tempDir = Join-Path $work 'temp'
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

$config = Join-Path $work 'config'
Set-Content -Path $config -Encoding utf8 -Value @(
    'language = en',
    'window-save-state = never',
    'confirm-close-surface = always'
)

# The XAML content lives in a child window of the top-level one, so the element with
# the most descendants is the one to search.
function Get-ContentWindow([IntPtr]$Handle) {
    $best = $Handle
    $bestCount = 0
    foreach ($candidate in @($Handle) + [CloseDialogNative]::Children($Handle)) {
        try {
            $element = [System.Windows.Automation.AutomationElement]::FromHandle($candidate)
            if (-not $element) { continue }
            $count = $element.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                [System.Windows.Automation.Condition]::TrueCondition).Count
            if ($count -gt $bestCount) { $bestCount = $count; $best = $candidate }
        } catch { }
    }
    return $best
}

function Get-Root([IntPtr]$Handle) {
    [System.Windows.Automation.AutomationElement]::FromHandle((Get-ContentWindow $Handle))
}

function Wait-Until([int]$milliseconds, [scriptblock]$condition) {
    $deadline = [DateTime]::UtcNow.AddMilliseconds($milliseconds)
    while ([DateTime]::UtcNow -lt $deadline) {
        $value = & $condition
        if ($value) { return $value }
        Start-Sleep -Milliseconds 100
    }
    return $null
}

# The dialog's Primary button is the bare "Close" (the tab button says "Close Tab" and
# the caption button says "Close Window").
function Get-CloseButton([IntPtr]$Handle) {
    foreach ($element in (Get-Root $Handle).FindAll([System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition)) {
        try {
            $current = $element.Current
            if ($current.ControlType -ne [System.Windows.Automation.ControlType]::Button) { continue }
            if ($current.Name -ne 'Close') { continue }
            return $element
        } catch { }
    }
    return $null
}

$log = Join-Path $tempDir 'gui-startup.log'
$saved = @{ TEMP = $env:TEMP; TMP = $env:TMP }
$env:TEMP = $tempDir
$env:TMP = $tempDir
try {
    $process = Start-Process -FilePath $Exe -PassThru -ArgumentList @(
        '--config-default-files=false',
        ('--config-file="{0}"' -f $config),
        '--window-save-state=never',
        '--no-session-save')
} finally {
    $env:TEMP = $saved.TEMP
    $env:TMP = $saved.TMP
}

$deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
do {
    Start-Sleep -Milliseconds 150
    $process.Refresh()
} until ($process.MainWindowHandle -ne 0 -or $process.HasExited -or [DateTime]::UtcNow -gt $deadline)

$hwnd = $process.MainWindowHandle
if ($hwnd -eq 0) {
    Write-Host 'FAIL: no window appeared'
    if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    $null = $process.WaitForExit(5000)
    if (-not $KeepArtifacts) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
    exit 1
}

[CloseDialogNative]::Focus($hwnd)

$failed = $false
try {
    $ui = Wait-Until ($TimeoutSeconds * 1000) { Get-Root $hwnd }
    if (-not $ui) { throw 'the window has no UI Automation element' }

    # Close through the window pattern; the app cancels the close and asks first.
    $window = [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)
    try {
        $window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close()
    } catch {
        # A window that does not expose the pattern still answers Alt+F4.
        [CloseDialogNative]::Key(0x12, $false)  # ALT
        [CloseDialogNative]::Key(0x73, $false)  # F4
        [CloseDialogNative]::Key(0x73, $true)
        [CloseDialogNative]::Key(0x12, $true)
    }

    $close = Wait-Until 8000 { Get-CloseButton $hwnd }
    if (-not $close) { throw 'the close-confirmation dialog never appeared' }

    # The dialog may live in its own popup window: focus the real top-level window it
    # belongs to, then let the dialog's own default button take the Enter.
    [CloseDialogNative]::Focus($hwnd)
    $close.SetFocus()

    # Enter must hit the dialog's default button, not the terminal underneath it.
    $down = [CloseDialogNative]::Key(0x0D, $false)
    Start-Sleep -Milliseconds 60
    $up = [CloseDialogNative]::Key(0x0D, $true)
    if ($down -ne 1 -or $up -ne 1) {
        throw "SendInput could not deliver Enter (down=$down up=$up); the check cannot run"
    }

    $exited = Wait-Until 8000 { if ($process.HasExited) { $true } }
    if (-not $exited) {
        $still = Get-CloseButton $hwnd
        Write-Host "diagnostic: dialog still open=$($null -ne $still) exited=$($process.HasExited)"
        if ($still) {
            $still.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
            $afterInvoke = Wait-Until 5000 { if ($process.HasExited) { $true } }
            Write-Host "diagnostic: InvokePattern closed=$($null -ne $afterInvoke)"
        }
        throw "Enter did not activate the dialog's Close button; the window is still open"
    }
    Write-Host 'PASS: Enter activates the close-confirmation dialog and closes the window'
} catch {
    Write-Host "FAIL: $($_.Exception.Message)"
    $failed = $true
} finally {
    if (-not $process.HasExited) {
        Stop-Process -Id $process.Id -Force
        $null = $process.WaitForExit(5000)
    }
}

if (Test-Path $log) {
    $errors = @(Get-Content $log | Where-Object { $_ -match '^\S+ \S+ ERROR\b' })
    if ($errors.Count -gt 0) {
        Write-Host 'log errors:'
        $errors | Select-Object -First 8 | ForEach-Object { Write-Host ('  ' + $_) }
        $failed = $true
    }
}

if (-not $failed) {
    if (-not $KeepArtifacts) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
    exit 0
}
Write-Host "FAIL: artifacts in $work"
exit 1
