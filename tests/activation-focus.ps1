<#
.SYNOPSIS
    Every frame hands the keyboard to its XAML input site, so a third-party window switcher
    cannot park it on the frame.

.DESCRIPTION
    PowerToys' Alt+` ("Window Hopper", the AltWindowCycle module) activates the chosen window
    with BringWindowToTop, SetForegroundWindow and then SetFocus on the *top-level* window.
    WinUI feeds every key to the child "InputSiteWindowClass" window, so afterwards the frame
    owns the keyboard: no routed XAML key event runs, and nothing can be typed or shortcut
    until a click puts the focus back. Windows Terminal never shows this because its
    IslandWindow hands the keyboard to the XAML island from WM_SETFOCUS; the input site does
    the same here.

    The check drives that same sequence at real windows and reads the keyboard back with
    GetGUIThreadInfo: after the mimic the focus must still be an input-site window under the
    frame that was activated, never the WinUIDesktopWin32WindowClass frame itself. It runs
    twice, on the window it started with and on a second one from Ctrl+Shift+N, because a
    process hosts several windows and each of them owes its own hand-off. It needs the
    foreground to itself, so no other Gui instance may be running. Exit code 0 when the
    keyboard stays in the island, 1 otherwise.

.EXAMPLE
    ./tests/activation-focus.ps1 -Exe 'D:\Programs\Gui\Gui.exe'

.EXAMPLE
    ./tests/activation-focus.ps1 -KeepArtifacts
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
    $Exe = Join-Path $repo 'windows/Gui/bin/x64/Release/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if (-not (Test-Path $Exe)) {
    throw "Gui.exe not found at $Exe; build it or pass -Exe"
}

$others = @(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($Exe)) -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path -ne $Exe })
if ($others.Count -gt 0) {
    throw "another Gui is running (PID $($others.Id -join ', ')); close it first"
}

if (-not ('ActivationNative' -as [type])) {
Add-Type @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class ActivationNative
{
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool attach);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool GetGUIThreadInfo(uint thread, ref GUITHREADINFO info);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr hwnd, StringBuilder name, int max);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr hwnd, uint flags);
    [DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();

    public delegate bool EnumWindowsProc(IntPtr hwnd, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int left, top, right, bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct GUITHREADINFO
    {
        public int cbSize; public int flags;
        public IntPtr hwndActive; public IntPtr hwndFocus; public IntPtr hwndCapture;
        public IntPtr hwndMenuOwner; public IntPtr hwndMoveSize; public IntPtr hwndCaret;
        public RECT rcCaret;
    }

    public static string ClassOf(IntPtr hwnd)
    {
        if (hwnd == IntPtr.Zero) return string.Empty;
        var name = new StringBuilder(256);
        return GetClassName(hwnd, name, name.Capacity) > 0 ? name.ToString() : string.Empty;
    }

    public static IntPtr FocusedWindow(uint thread)
    {
        var info = new GUITHREADINFO();
        info.cbSize = Marshal.SizeOf(typeof(GUITHREADINFO));
        return GetGUIThreadInfo(thread, ref info) ? info.hwndFocus : IntPtr.Zero;
    }

    // GA_ROOT: the top-level window a child hangs off.
    public static IntPtr RootOf(IntPtr hwnd) => hwnd == IntPtr.Zero ? IntPtr.Zero : GetAncestor(hwnd, 2);

    // The windows this process shows: one WinUIDesktopWin32WindowClass per terminal window.
    public static IntPtr[] Frames(uint pid)
    {
        var found = new List<IntPtr>();
        EnumWindows((hwnd, unused) =>
        {
            uint owner;
            GetWindowThreadProcessId(hwnd, out owner);
            if (owner == pid && IsWindowVisible(hwnd) && ClassOf(hwnd) == "WinUIDesktopWin32WindowClass")
            {
                found.Add(hwnd);
            }
            return true;
        }, IntPtr.Zero);
        return found.ToArray();
    }

    // Plain activation, the shape Alt+Tab leaves behind: raise the window, let the app decide
    // what holds the keyboard.
    public static bool BringForeground(IntPtr hwnd)
    {
        uint me = GetCurrentThreadId();
        uint owner = GetWindowThreadProcessId(GetForegroundWindow(), out _);
        if (owner != 0 && owner != me) AttachThreadInput(me, owner, true);
        BringWindowToTop(hwnd);
        bool raised = SetForegroundWindow(hwnd);
        if (owner != 0 && owner != me) AttachThreadInput(me, owner, false);
        return raised;
    }

    // PowerToys' AltWindowCycle ForceForeground(): the same, plus SetFocus on the frame.
    public static IntPtr ForceForeground(IntPtr hwnd)
    {
        uint me = GetCurrentThreadId();
        uint owner = GetWindowThreadProcessId(GetForegroundWindow(), out _);
        if (owner != 0 && owner != me) AttachThreadInput(me, owner, true);
        BringWindowToTop(hwnd);
        SetForegroundWindow(hwnd);
        IntPtr previous = SetFocus(hwnd);
        if (owner != 0 && owner != me) AttachThreadInput(me, owner, false);
        return previous;
    }

    // Ctrl+Shift+N, the default "new_window" chord.
    public static void NewWindowChord()
    {
        const byte control = 0x11, shift = 0x10, n = 0x4E;
        keybd_event(control, 0, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60);
        keybd_event(shift, 0, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60);
        keybd_event(n, 0, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60);
        keybd_event(n, 0, 2, UIntPtr.Zero); System.Threading.Thread.Sleep(60);
        keybd_event(shift, 0, 2, UIntPtr.Zero); System.Threading.Thread.Sleep(60);
        keybd_event(control, 0, 2, UIntPtr.Zero);
    }
}
"@
}

function Get-FocusClass([uint32]$thread) {
    $focus = [ActivationNative]::FocusedWindow($thread)
    if ($focus -eq [IntPtr]::Zero) { return '<none>' }
    return [ActivationNative]::ClassOf($focus)
}

# The keyboard is on an input site that belongs to this frame, not merely somewhere in the
# process: the two windows of a run share one UI thread.
function Test-KeyboardInIsland([uint32]$thread, [IntPtr]$frame) {
    $focus = [ActivationNative]::FocusedWindow($thread)
    if ($focus -eq [IntPtr]::Zero) { return $false }
    if ([ActivationNative]::ClassOf($focus) -ne 'InputSiteWindowClass') { return $false }
    return [ActivationNative]::RootOf($focus) -eq $frame
}

function Wait-KeyboardInIsland([uint32]$thread, [IntPtr]$frame, [int]$milliseconds) {
    $deadline = [DateTime]::UtcNow.AddMilliseconds($milliseconds)
    while ([DateTime]::UtcNow -lt $deadline) {
        if (Test-KeyboardInIsland $thread $frame) { return $true }
        Start-Sleep -Milliseconds 100
    }
    return $false
}

function Wait-Frames([uint32]$processId, [int]$count, [int]$milliseconds) {
    $deadline = [DateTime]::UtcNow.AddMilliseconds($milliseconds)
    while ([DateTime]::UtcNow -lt $deadline) {
        $frames = @([ActivationNative]::Frames($processId))
        if ($frames.Count -ge $count) { return $frames }
        Start-Sleep -Milliseconds 150
    }
    return @([ActivationNative]::Frames($processId))
}

$work = Join-Path $env:TEMP ('gui-activation-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$tempDir = Join-Path $work 'temp'
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

$config = Join-Path $work 'config'
Set-Content -Path $config -Encoding utf8 -Value @(
    'language = en',
    'window-save-state = never'
)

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

$pid0 = 0
$thread = [ActivationNative]::GetWindowThreadProcessId($hwnd, [ref]$pid0)
$failed = $false

function Test-Frame([IntPtr]$frame, [string]$label) {
    # Plain activation: the island must be the one holding the keyboard afterwards.
    [void][ActivationNative]::BringForeground($frame)
    Start-Sleep -Milliseconds 300
    if (-not (Wait-KeyboardInIsland $thread $frame 5000)) {
        Write-Host ("FAIL: {0}: the input site never took the keyboard after a plain activation (focus: {1})" -f
            $label, (Get-FocusClass $thread))
        return $false
    }

    # The switcher's sequence, SetFocus on the frame included.
    $mimic = [ActivationNative]::ForceForeground($frame)
    Write-Host ("{0}: mimicked PowerToys' ForceForeground; SetFocus returned {1}" -f
        $label, [ActivationNative]::ClassOf($mimic))
    Start-Sleep -Milliseconds 400

    if (-not (Wait-KeyboardInIsland $thread $frame 3000)) {
        Write-Host ("FAIL: {0}: the frame kept the keyboard (focus: {1}); typing and every shortcut are lost" -f
            $label, (Get-FocusClass $thread))
        return $false
    }
    Write-Host ("PASS: {0}: the keyboard stayed in the XAML input site" -f $label)
    return $true
}

try {
    if (-not (Test-Frame $hwnd 'first window')) { $failed = $true }

    # A second window of the same process owes its own hand-off: the input sites are tracked
    # per window, so one window's registration must not leave the next one bare.
    if (-not $failed) {
        [ActivationNative]::NewWindowChord()
        $frames = Wait-Frames $pid0 2 10000
        $second = @($frames | Where-Object { $_ -ne $hwnd })
        if ($second.Count -eq 0) {
            Write-Host 'FAIL: Ctrl+Shift+N opened no second window'
            $failed = $true
        } elseif (-not (Test-Frame $second[0] 'second window')) {
            $failed = $true
        }
    }
} catch {
    Write-Host "FAIL: $($_.Exception.Message)"
    $failed = $true
} finally {
    if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    $null = $process.WaitForExit(5000)
    if (-not $KeepArtifacts) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($failed) { exit 1 }
exit 0
