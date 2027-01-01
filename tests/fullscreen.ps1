<#
.SYNOPSIS
    Fullscreen takes the title strip away, and leaving it puts the window back.

.DESCRIPTION
    Ghostty's toggle_fullscreen only replaces the window's presenter. The strip this app draws
    in place of a title bar - the tab chips and the three window buttons - stayed on screen over
    the terminal, and Windows had no placement to hand back to the fresh borderless presenter
    the window returns to, so leaving fullscreen left the window at the screen's bounds: it read
    as "fullscreen cannot be exited".

    This script drives Ctrl+Enter with SendInput and reads the window back from Win32 and UI
    Automation: in fullscreen the window must fill the monitor and expose no Minimize button,
    and both windowed returns - from a normal window and from a maximized one - must land on the
    exact rect the window had before. The measurement runs at the same DPI awareness the app
    uses (per-monitor v2); GetWindowRect virtualizes below that, and the numbers then mix two
    scales.

    Exit code 0 when every step holds, 1 otherwise.
#>
[CmdletBinding()]
param(
    [string]$Exe = '',
    [int]$TimeoutSeconds = 20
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

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms

if (-not ('FullscreenNative' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;

public struct FullscreenRect { public int Left, Top, Right, Bottom; }

public static class FullscreenNative
{
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int command);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after,
        int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint attach, uint attachTo, bool on);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool PeekMessage(out MSG msg, IntPtr hwnd,
        uint min, uint max, uint remove);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();

    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int x, y; }
    [StructLayout(LayoutKind.Sequential)] public struct MSG {
        public IntPtr hwnd; public uint message; public UIntPtr wParam, lParam;
        public uint time; public POINT pt;
    }

    // SetForegroundWindow is refused while another process owns the foreground, which is the
    // normal state when an automated run starts. Sharing the foreground thread's input queue
    // for the call lets the window take it. The window is never restored here: SW_RESTORE
    // would un-maximize it and change what "leaving fullscreen restores maximize" measures.
    public static bool ForceForeground(IntPtr hwnd) {
        MSG msg;
        PeekMessage(out msg, IntPtr.Zero, 0, 0, 0);
        for (int attempt = 0; attempt < 20; attempt++) {
            if (GetForegroundWindow() == hwnd) return true;
            if (IsIconic(hwnd)) ShowWindow(hwnd, 9);
            SetWindowPos(hwnd, new IntPtr(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0040);
            IntPtr foreground = GetForegroundWindow();
            uint pid;
            uint foregroundThread = GetWindowThreadProcessId(foreground, out pid);
            uint current = GetCurrentThreadId();
            bool attached = foregroundThread != 0 && foregroundThread != current &&
                AttachThreadInput(current, foregroundThread, true);
            try {
                BringWindowToTop(hwnd);
                SetForegroundWindow(hwnd);
                SetFocus(hwnd);
            } finally {
                if (attached) AttachThreadInput(current, foregroundThread, false);
            }
            if (GetForegroundWindow() == hwnd) return true;
            System.Threading.Thread.Sleep(100);
        }
        return false;
    }
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out FullscreenRect rect);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] public static extern IntPtr GetWindowLongPtr(IntPtr hwnd, int index);
    [DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    public delegate bool EnumProc(IntPtr handle, IntPtr param);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc callback, IntPtr param);

    public static IntPtr[] Children(IntPtr parent)
    {
        var list = new System.Collections.Generic.List<IntPtr>();
        EnumChildWindows(parent, (handle, param) => { list.Add(handle); return true; }, IntPtr.Zero);
        return list.ToArray();
    }
}
'@
}

# The app is per-monitor v2. Ask for the same awareness before the first measurement: below it
# GetWindowRect virtualizes, and a fullscreen rect then reads as half its real size.
$null = [FullscreenNative]::SetProcessDpiAwarenessContext([IntPtr](-4))

function Send-Chord([byte]$modifier, [byte]$key) {
    [FullscreenNative]::keybd_event($modifier, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
    [FullscreenNative]::keybd_event($key, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
    [FullscreenNative]::keybd_event($key, 0, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
    [FullscreenNative]::keybd_event($modifier, 0, 2, [UIntPtr]::Zero)
}

# SendInput goes to whatever holds the foreground, so wait until the window has it before
# pressing a chord; a SetForegroundWindow that lost the race would send the chord elsewhere.
function Focus-Window([IntPtr]$hwnd) {
    return [FullscreenNative]::ForceForeground($hwnd)
}

function Send-ChordTo([IntPtr]$hwnd, [byte]$modifier, [byte]$key) {
    if (-not (Focus-Window $hwnd)) { throw 'the window did not take the foreground' }
    Send-Chord $modifier $key
}

$VK_CONTROL = 0x11
$VK_RETURN = 0x0D
$VK_LWIN = 0x5B
$VK_UP = 0x26

function Read-State([IntPtr]$hwnd) {
    $rect = New-Object FullscreenRect
    $null = [FullscreenNative]::GetWindowRect($hwnd, [ref]$rect)
    $style = [FullscreenNative]::GetWindowLongPtr($hwnd, -16).ToInt64()
    [pscustomobject]@{
        X = $rect.Left
        Y = $rect.Top
        Width = $rect.Right - $rect.Left
        Height = $rect.Bottom - $rect.Top
        FullScreen = ($style -band 0x00C00000) -eq 0
        Maximized = ($style -band 0x01000000) -ne 0
    }
}

function Read-ContentRoot([IntPtr]$hwnd) {
    # WinUI hosts the XAML content in a child window, so the tree is queried from whichever
    # window exposes it.
    $best = $hwnd
    $bestCount = 0
    foreach ($candidate in @($hwnd) + [FullscreenNative]::Children($hwnd)) {
        try {
            $element = [System.Windows.Automation.AutomationElement]::FromHandle($candidate)
            if (-not $element) { continue }
            $count = $element.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                [System.Windows.Automation.Condition]::TrueCondition).Count
            if ($count -gt $bestCount) { $bestCount = $count; $best = $candidate }
        }
        catch { }
    }
    return $best
}

function Test-CaptionButton([IntPtr]$hwnd) {
    # The header draws the window buttons; collapsed, they leave the automation tree.
    $root = [System.Windows.Automation.AutomationElement]::FromHandle((Read-ContentRoot $hwnd))
    if (-not $root) { return $false }
    $byName = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, 'Minimize')
    $byType = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::Button)
    return $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.AndCondition($byName, $byType))).Count -gt 0
}

$problems = New-Object System.Collections.Generic.List[string]
function Test-Step([string]$label, [bool]$ok, [string]$detail) {
    if ($ok) { Write-Host "ok   $label - $detail" }
    else { Write-Host "FAIL $label - $detail"; $problems.Add($label) }
}

$process = Start-Process -FilePath $Exe -ArgumentList '--no-session-save', '--language=en', '-e', 'cmd.exe' -PassThru
try {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($process.MainWindowHandle -eq 0 -and $watch.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        Start-Sleep -Milliseconds 100
        $process.Refresh()
    }
    $hwnd = $process.MainWindowHandle
    if ($hwnd -eq 0) { throw "the window did not appear within $TimeoutSeconds s" }
    Start-Sleep -Milliseconds 1500
    $null = Focus-Window $hwnd

    $windowed = Read-State $hwnd
    Test-Step 'windowed chrome' (Test-CaptionButton $hwnd) 'the Minimize button is on screen'

    # Normal window -> fullscreen: fills the monitor, no title strip.
    Send-ChordTo $hwnd $VK_CONTROL $VK_RETURN
    Start-Sleep -Milliseconds 1500
    $full = Read-State $hwnd
    $screen = [System.Windows.Forms.Screen]::FromHandle($hwnd).Bounds
    Test-Step 'fullscreen presenter' $full.FullScreen "no caption style (rect $($full.Width)x$($full.Height))"
    Test-Step 'fullscreen fills the monitor' `
        ($full.X -eq $screen.X -and $full.Y -eq $screen.Y -and
         $full.Width -eq $screen.Width -and $full.Height -eq $screen.Height) `
        "window $($full.X),$($full.Y) $($full.Width)x$($full.Height) vs monitor $($screen.X),$($screen.Y) $($screen.Width)x$($screen.Height)"
    Test-Step 'fullscreen hides the window buttons' (-not (Test-CaptionButton $hwnd)) 'no Minimize button in the tree'

    # Fullscreen -> back: the same rect, and the strip again.
    Send-ChordTo $hwnd $VK_CONTROL $VK_RETURN
    Start-Sleep -Milliseconds 1500
    $back = Read-State $hwnd
    Test-Step 'leaving fullscreen restores the rect' `
        ($back.X -eq $windowed.X -and $back.Y -eq $windowed.Y -and
         $back.Width -eq $windowed.Width -and $back.Height -eq $windowed.Height -and
         -not $back.FullScreen) `
        "$($back.X),$($back.Y) $($back.Width)x$($back.Height) vs $($windowed.X),$($windowed.Y) $($windowed.Width)x$($windowed.Height)"
    Test-Step 'windowed chrome returns' (Test-CaptionButton $hwnd) 'the Minimize button is on screen'

    # Maximized -> fullscreen -> back: maximized again, on the same rect.
    Send-ChordTo $hwnd $VK_LWIN $VK_UP
    Start-Sleep -Milliseconds 1200
    $maximized = Read-State $hwnd
    Test-Step 'maximize' $maximized.Maximized "rect $($maximized.Width)x$($maximized.Height)"

    Send-ChordTo $hwnd $VK_CONTROL $VK_RETURN
    Start-Sleep -Milliseconds 1500
    $fullFromMax = Read-State $hwnd
    Test-Step 'fullscreen from a maximized window' $fullFromMax.FullScreen "rect $($fullFromMax.Width)x$($fullFromMax.Height)"

    Send-ChordTo $hwnd $VK_CONTROL $VK_RETURN
    Start-Sleep -Milliseconds 1500
    $maxBack = Read-State $hwnd
    Test-Step 'leaving fullscreen restores maximize' `
        ($maxBack.Maximized -and -not $maxBack.FullScreen -and
         $maxBack.X -eq $maximized.X -and $maxBack.Y -eq $maximized.Y -and
         $maxBack.Width -eq $maximized.Width -and $maxBack.Height -eq $maximized.Height) `
        "maximized=$($maxBack.Maximized) rect $($maxBack.X),$($maxBack.Y) $($maxBack.Width)x$($maxBack.Height) vs $($maximized.X),$($maximized.Y) $($maximized.Width)x$($maximized.Height)"
}
finally {
    $process.Refresh()
    if (-not $process.HasExited) {
        $null = $process.CloseMainWindow()
        if (-not $process.WaitForExit(5000)) { Stop-Process -Id $process.Id -Force }
    }
}

if ($problems.Count -gt 0) {
    Write-Host ''
    Write-Host "FAIL: $($problems -join ', ')"
    exit 1
}

Write-Host ''
Write-Host 'PASS: fullscreen owns the window and gives it back'
exit 0
