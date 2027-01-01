<#
.SYNOPSIS
    The command palette is built from the action catalog: every row shows its label and the
    chord the key map leaves active, and a row runs the same handler its chord does.

.DESCRIPTION
    The palette rows, the shortcut page and the key dispatcher used to be parallel lists: the
    palette carried the handlers, a label-matching table tied rows to action ids, and the key
    bindings were yet another list. A missing or renamed entry failed only in a window, so
    this check pins the parity from the outside.

    It starts its own Gui with the default config files dropped (so the user's keybinds
    cannot change the scenario), opens the palette with Ctrl+Shift+P and reads the row labels
    and the New Tab chord chip back through UI Automation. It then runs New Tab from the
    palette and the Ctrl+Shift+T default chord, checking that each adds one tab chip.

    Exit code 0 = pass, 1 = a label, chord or handler is missing, 2 = the automation tree
    could not be driven here.

.EXAMPLE
    ./tests/action-catalog.ps1
#>
[CmdletBinding()]
param(
    [string]$Exe = ''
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

if (-not ('ActionCatalogWindow' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Threading;
public static class ActionCatalogWindow {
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
    // SetForegroundWindow is refused while another process owns the foreground; sharing its
    // input queue for the call lets the window take the keyboard the synthetic keys target.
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
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flag, uint dx, uint dy,
        uint data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr handle, out RECT rect);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    public static void Wheel(int notches) {
        mouse_event(0x0800, 0, 0, unchecked((uint)(-120 * notches)), UIntPtr.Zero);
    }
    public static void ClickAt(int x, int y) {
        SetCursorPos(x, y);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
    }
    public static void Click(IntPtr handle) {
        RECT rect;
        GetWindowRect(handle, out rect);
        ClickAt((rect.Left + rect.Right) / 2, (rect.Top + rect.Bottom) / 2);
    }
}
'@
}

# UIA and user32 must agree on physical pixels for the row click to land.
[ActionCatalogWindow]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null

# WinUI hosts the XAML content in a child window; querying the top-level handle reaches the
# same tree in this build, and a missing child is simply an empty result.
function Get-AutomationRoot([IntPtr]$handle) {
    return [System.Windows.Automation.AutomationElement]::FromHandle($handle)
}

function Test-NamedElement([IntPtr]$handle, $controlType, [string]$name) {
    $root = Get-AutomationRoot $handle
    $byName = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, $name)
    $byType = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty, $controlType)
    $both = New-Object System.Windows.Automation.AndCondition($byName, $byType)
    return $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $both).Count -gt 0
}

function Get-ElementRect([IntPtr]$handle, $controlType, [string]$name) {
    $root = Get-AutomationRoot $handle
    $byName = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, $name)
    $byType = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty, $controlType)
    $both = New-Object System.Windows.Automation.AndCondition($byName, $byType)
    # Rows outside the palette's viewport report a NaN rectangle, and a hidden level can
    # hold a second element with the same text; only a laid-out one is clickable.
    foreach ($found in $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $both)) {
        $rect = $found.Current.BoundingRectangle
        if (-not [double]::IsNaN($rect.Width) -and -not [double]::IsInfinity($rect.Width)) { return $rect }
    }
    return $null
}

function Get-TabCount([IntPtr]$handle) {
    $root = Get-AutomationRoot $handle
    $byName = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, 'Close Tab')
    $byType = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::Button)
    $both = New-Object System.Windows.Automation.AndCondition($byName, $byType)
    return $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $both).Count
}

function Test-PaletteOpen([IntPtr]$handle) {
    return Test-NamedElement $handle ([System.Windows.Automation.ControlType]::Text) 'Quit'
}

function Focus-Window([IntPtr]$handle) {
    return [ActionCatalogWindow]::ForceForeground($handle)
}

# Synthetic keys only reach an activated window here, and the first chord after launch can
# miss while the pane is still wiring its shell. Every step re-activates and retries.
function Open-Palette([IntPtr]$handle) {
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        $null = Focus-Window $handle
        [System.Windows.Forms.SendKeys]::SendWait('^+p')
        Start-Sleep -Milliseconds 900
        if (Test-PaletteOpen $handle) { return $true }
    }
    return $false
}

function Wait-TabCount([IntPtr]$handle, [int]$expected) {
    for ($attempt = 1; $attempt -le 8; $attempt++) {
        if ((Get-TabCount $handle) -eq $expected) { return $true }
        Start-Sleep -Milliseconds 400
    }
    return $false
}

$scratch = Join-Path $env:TEMP ("gui-action-catalog-" + $PID)
New-Item -ItemType Directory -Force -Path $scratch | Out-Null
$scratchConfig = Join-Path $scratch 'config'
[IO.File]::WriteAllText($scratchConfig, '')

$launch = @(
    '--config-default-files=false',
    "--config-file=$scratchConfig",
    '--language=en',
    '--no-session-save',
    '-e', 'cmd.exe'
)
$process = Start-Process -FilePath $Exe -ArgumentList $launch -PassThru
$failed = $false
try {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $process.Refresh()
    while ($process.MainWindowHandle -eq 0 -and $watch.Elapsed.TotalSeconds -lt 30) {
        Start-Sleep -Milliseconds 25
        $process.Refresh()
    }
    if ($process.MainWindowHandle -eq 0) { throw 'the window did not appear' }
    $handle = $process.MainWindowHandle
    Start-Sleep -Seconds 6
    $null = Focus-Window $handle
    [ActionCatalogWindow]::Click($handle)
    Start-Sleep -Milliseconds 600

    $tabsBefore = Get-TabCount $handle
    if ($tabsBefore -lt 1) {
        Write-Host 'SKIP: the tab chips are not exposed by UI Automation here'
        exit 2
    }
    if (-not (Open-Palette $handle)) {
        Write-Host 'SKIP: the palette could not be opened through synthetic keys here'
        exit 2
    }

    $expected = @(
        'New Tab', 'New Window', 'Quit',
        'Toggle Split Zoom', 'Start Search',
        'Copy Selection as Plain Text to Clipboard',
        'Ctrl+Shift+T'
    )
    $missing = @()
    foreach ($label in $expected) {
        if (-not (Test-NamedElement $handle ([System.Windows.Automation.ControlType]::Text) $label)) {
            $missing += $label
        }
    }
    if ($missing.Count -gt 0) {
        Write-Host "FAIL: palette is missing $($missing -join ', ')"
        $failed = $true
    }

    [System.Windows.Forms.SendKeys]::SendWait('{ESC}')
    Start-Sleep -Milliseconds 500

    # A palette row runs the catalog handler. The row is clicked directly: a synthetic
    # keystroke would depend on the search box having taken keyboard focus.
    if (-not (Open-Palette $handle)) {
        Write-Host 'FAIL: the palette did not reopen for the row check'
        $failed = $true
    }
    else {
        # The New Tab row sits below the first screenful; scroll the list under the pointer
        # until its text has a real rectangle, then click the row itself.
        $rect = Get-ElementRect $handle ([System.Windows.Automation.ControlType]::Text) 'New Tab'
        for ($notch = 0; $notch -lt 30 -and $null -eq $rect; $notch++) {
            [ActionCatalogWindow]::Wheel(3)
            Start-Sleep -Milliseconds 120
            $rect = Get-ElementRect $handle ([System.Windows.Automation.ControlType]::Text) 'New Tab'
        }
        if ($null -eq $rect) {
            Write-Host 'FAIL: the New Tab palette row could not be scrolled into view'
            $failed = $true
        }
        else {
            [ActionCatalogWindow]::ClickAt(
                [int](($rect.Left + $rect.Right) / 2), [int](($rect.Top + $rect.Bottom) / 2))
            if (-not (Wait-TabCount $handle ($tabsBefore + 1))) {
                Write-Host "FAIL: the New Tab palette row left $(Get-TabCount $handle) tabs, expected $($tabsBefore + 1)"
                $failed = $true
            }
        }
    }

    # The default chord reaches the same registry.
    $null = Focus-Window $handle
    [System.Windows.Forms.SendKeys]::SendWait('^+t')
    if (-not (Wait-TabCount $handle ($tabsBefore + 2))) {
        Write-Host "FAIL: Ctrl+Shift+T left $(Get-TabCount $handle) tabs, expected $($tabsBefore + 2)"
        $failed = $true
    }

    if (-not $failed) { Write-Host 'PASS: the palette rows and the default chords run the catalog actions' }
}
finally {
    # CloseMainWindow asks for confirmation while a shell runs, so stop only the instance
    # this run launched.
    $process.Refresh()
    if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    Remove-Item -Recurse -Force $scratch -ErrorAction SilentlyContinue
}

if ($failed) { exit 1 }
exit 0
