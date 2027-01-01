<#
.SYNOPSIS
    Regression check for the split close layout: splitting several times in one direction
    and then closing the pane at the opposite end must leave every survivor laid out across
    the window.

.DESCRIPTION
    Closing a pane used to leave part of the window blank: the open animation clipped the
    split grid it grew in, and that clip was never cleared. A nested grid made by repeated
    splits therefore kept a clip at its old (half-window) size; when it later became the
    root and grew, everything past the old bounds was hidden. Splits in either axis have
    the same failure: the far half of the window (right for left/right splits, bottom for
    up/down splits) goes blank.

    For every direction the pass starts its own Gui with all four split-left/right/up/down
    chords pinned (so the user's keybinds cannot change the scenario), opens $Splits panes
    with that direction's chord, closes the pane at the opposite end, and then checks every
    surviving pane's header button. Layout keeps those buttons finite for all panes; a pane
    hidden behind a stale clip reports an empty or infinite rectangle to UI Automation.

    Exit code 0 = pass, 1 = the layout regressed in some direction, 2 = the automation tree
    could not be driven here (a service or non-interactive desktop can hide the window's
    content).

    Build the Release x64 payload first; close any running Gui.exe.
#>
[CmdletBinding()]
param(
    [string]$Exe = "",
    [int]$Splits = 4,
    [ValidateSet('left', 'right', 'up', 'down')]
    [string[]]$Directions = @('left', 'right', 'up', 'down')
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $root 'windows/Gui/bin/x64/Release/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if (-not (Test-Path $Exe)) { throw "Gui.exe not found at $Exe; build Release x64 first." }
if (Get-Process -Name Gui -ErrorAction SilentlyContinue) {
    throw 'Gui.exe is already running; close it before running this check.'
}

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms

if (-not ('SplitLayoutWindow' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Threading;
public static class SplitLayoutWindow {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr handle);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr handle, int command);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr handle, IntPtr after,
        int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr handle);
    [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr handle);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint attach, uint attachTo, bool on);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr handle, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr handle);
    [DllImport("user32.dll")] public static extern bool PeekMessage(out MSG msg, IntPtr handle,
        uint min, uint max, uint remove);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();

    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int x, y; }
    [StructLayout(LayoutKind.Sequential)] public struct MSG {
        public IntPtr hwnd; public uint message; public UIntPtr wParam, lParam;
        public uint time; public POINT pt;
    }

    // SetForegroundWindow is refused while another process owns the foreground, which is the
    // normal state when an automated run starts. Sharing the foreground thread's input queue
    // for the call lets the window take it; a visible window also has to be topmost or a
    // later SetForegroundWindow loses to whatever the user has in front.
    public static bool ForceForeground(IntPtr handle) {
        MSG msg;
        PeekMessage(out msg, IntPtr.Zero, 0, 0, 0);
        for (int attempt = 0; attempt < 20; attempt++) {
            if (GetForegroundWindow() == handle) return true;
            if (IsIconic(handle)) ShowWindow(handle, 9);
            SetWindowPos(handle, new IntPtr(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0040);
            IntPtr foreground = GetForegroundWindow();
            uint pid;
            uint foregroundThread = GetWindowThreadProcessId(foreground, out pid);
            uint current = GetCurrentThreadId();
            bool attached = foregroundThread != 0 && foregroundThread != current &&
                AttachThreadInput(current, foregroundThread, true);
            try {
                BringWindowToTop(handle);
                SetForegroundWindow(handle);
                SetFocus(handle);
            } finally {
                if (attached) AttachThreadInput(current, foregroundThread, false);
            }
            if (GetForegroundWindow() == handle) return true;
            Thread.Sleep(100);
        }
        return false;
    }
}
'@
}
if (-not ('SplitLayoutChildren' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class SplitLayoutChildren {
    public delegate bool EnumProc(IntPtr handle, IntPtr param);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent,
        EnumProc callback, IntPtr param);
    public static IntPtr[] Children(IntPtr parent) {
        var list = new System.Collections.Generic.List<IntPtr>();
        EnumChildWindows(parent, (handle, param) => { list.Add(handle); return true; }, IntPtr.Zero);
        return list.ToArray();
    }
}
'@
}

# WinUI hosts the XAML content in a child window, so the automation tree has to be queried
# from whichever window exposes it (the same rule the other UI checks follow).
function Get-AutomationRoot([IntPtr]$handle) {
    $best = $handle
    $bestCount = 0
    foreach ($candidate in @($handle) + [SplitLayoutChildren]::Children($handle)) {
        try {
            $element = [System.Windows.Automation.AutomationElement]::FromHandle($candidate)
            if (-not $element) { continue }
            $count = $element.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                [System.Windows.Automation.Condition]::TrueCondition).Count
            if ($count -gt $bestCount) { $bestCount = $count; $best = $candidate }
        }
        catch {
            # A window without a UIA provider is simply not the content window.
        }
    }
    return $best
}

# Every button counts, even when its rectangle is clipped away: a pane narrowed by a chain
# of splits can report an empty or infinite rect for its header buttons. Filtering those out
# left panes open in the perf churn; the same trap applies here.
function Find-AutomationButtons([IntPtr]$handle, [string]$name) {
    $root = [System.Windows.Automation.AutomationElement]::FromHandle((Get-AutomationRoot $handle))
    $byName = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, $name)
    $byType = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::Button)
    $both = New-Object System.Windows.Automation.AndCondition($byName, $byType)
    $buttons = @()
    foreach ($item in $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $both)) {
        $buttons += $item
    }
    return ,$buttons
}

function Invoke-AutomationButton($button) {
    $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
}

function Focus-Window([IntPtr]$handle) {
    return [SplitLayoutWindow]::ForceForeground($handle)
}

function Test-Finite($value) {
    return $value -is [double] -and -not [double]::IsNaN($value) -and -not [double]::IsInfinity($value)
}

# The pane at the end opposite the split direction: splitting left puts the new panes on the
# left, so the original (and the promotion that exposes the stale clip) is at the right end,
# and so on. A clipped pane's button reports an infinite rect and cannot be that pane.
function Get-OppositeEndButton([IntPtr]$handle, [string]$direction) {
    $best = $null
    $bestValue = 0.0
    $first = $true
    foreach ($button in (Find-AutomationButtons $handle 'Close Pane')) {
        $rect = $button.Current.BoundingRectangle
        if (-not (Test-Finite $rect.X) -or -not (Test-Finite $rect.Y)) { continue }
        $value = if ($direction -eq 'left' -or $direction -eq 'right') { $rect.X } else { $rect.Y }
        $better = switch ($direction) {
            'left'  { $first -or $value -gt $bestValue }
            'up'    { $first -or $value -gt $bestValue }
            'right' { $first -or $value -lt $bestValue }
            'down'  { $first -or $value -lt $bestValue }
        }
        if ($better) { $bestValue = $value; $best = $button; $first = $false }
    }
    return $best
}

$launch = '--no-session-save --language=en ' +
    '--keybind=ctrl+shift+l=new_split:left --keybind=ctrl+shift+r=new_split:right ' +
    '--keybind=ctrl+shift+u=new_split:up --keybind=ctrl+shift+d=new_split:down ' +
    '-e cmd.exe'
$chords = @{ left = '^+l'; right = '^+r'; up = '^+u'; down = '^+d' }
$failed = $false

foreach ($direction in $Directions) {
    $process = Start-Process -FilePath $Exe -ArgumentList $launch -PassThru
    try {
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $process.Refresh()
        while ($process.MainWindowHandle -eq 0 -and $watch.Elapsed.TotalSeconds -lt 30) {
            Start-Sleep -Milliseconds 25
            $process.Refresh()
        }
        if ($process.MainWindowHandle -eq 0) { throw "the window did not appear ($direction)" }
        $handle = $process.MainWindowHandle
        Start-Sleep -Seconds 4
        if (-not (Focus-Window $handle)) {
            Write-Host "SKIP: the window did not take the foreground ($direction)"
            exit 2
        }

        $start = Find-AutomationButtons $handle 'Close Pane'
        if ($start.Count -lt 1) {
            Write-Host 'SKIP: the pane actions are not exposed by UI Automation here'
            exit 2
        }

        for ($i = 1; $i -le $Splits; $i++) {
            if (-not (Focus-Window $handle)) {
                Write-Host "SKIP: the window did not take the foreground ($direction)"
                exit 2
            }
            [System.Windows.Forms.SendKeys]::SendWait($chords[$direction])
            Start-Sleep -Milliseconds 900
            $closes = Find-AutomationButtons $handle 'Close Pane'
            if ($closes.Count -ne $start.Count + $i) {
                Write-Host "SKIP: expected $($start.Count + $i) panes after split $i ($direction), saw $($closes.Count)"
                exit 2
            }
        }

        $target = Get-OppositeEndButton $handle $direction
        if ($null -eq $target) {
            Write-Host "SKIP: the pane at the opposite end could not be located ($direction)"
            exit 2
        }

        Invoke-AutomationButton $target
        Start-Sleep -Milliseconds 1200
        $null = Focus-Window $handle

        $after = Find-AutomationButtons $handle 'Close Pane'
        $expected = $start.Count + $Splits - 1
        if ($after.Count -ne $expected) {
            Write-Host "FAIL ($direction): expected $expected panes after closing the far one, saw $($after.Count)"
            $failed = $true
            continue
        }

        # Layout keeps every surviving pane's header button finite. A pane hidden behind the
        # stale clip (the far half of the window blank) loses its rectangle instead.
        $clipped = 0
        foreach ($button in $after) {
            $rect = $button.Current.BoundingRectangle
            if (-not (Test-Finite $rect.X) -or -not (Test-Finite $rect.Y)) { $clipped++ }
        }

        if ($clipped -gt 0) {
            Write-Host "FAIL ($direction): $clipped of $($after.Count) panes are clipped away - the survivors do not fill the window"
            $failed = $true
        }
        else {
            Write-Host "PASS ($direction): the surviving panes fill the window"
        }
    }
    finally {
        $process.Refresh()
        if (-not $process.HasExited) {
            [SplitLayoutWindow]::SetWindowPos($process.MainWindowHandle, (New-Object IntPtr(-2)), 0, 0, 0, 0, 0x0043) | Out-Null
            $null = $process.CloseMainWindow()
            if (-not $process.WaitForExit(5000)) { Stop-Process -Id $process.Id -Force }
        }
    }
}

if ($failed) { exit 1 }
exit 0
