<#
.SYNOPSIS
    Settings opens in a window of its own, and a second request reuses that window.

.DESCRIPTION
    Settings used to be a layer over the terminal window. It now opens a separate window,
    so the checks here are about the window rather than the page: Ctrl+, must add a second
    top-level window titled "Settings" while the terminal keeps its tabs, a second Ctrl+,
    must not open a third window, and closing the settings window must leave the terminal
    window (and its shells) alone. A config reload in the terminal window must keep the
    foreground there: the settings page rebuild used to focus a control inside the settings
    window, and focusing a background window activates it.

    It starts its own Gui with the default config files dropped, so the user's keybinds
    cannot change the scenario.

    Exit code 0 = pass, 1 = the window did not behave as described, 2 = the automation tree
    could not be driven here.

.EXAMPLE
    ./tests/settings-window.ps1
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
if (-not (Test-Path $Exe)) { throw "Gui.exe not found at $Exe; build x64 first." }
if (Get-Process -Name Gui -ErrorAction SilentlyContinue) {
    throw 'Gui.exe is already running; close it before running this check.'
}

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms

if (-not ('SettingsWindowProbe' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class SettingsWindowProbe {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr handle);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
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
            System.Threading.Thread.Sleep(100);
        }
        return false;
    }
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr l);
    public delegate bool EnumProc(IntPtr handle, IntPtr param);
    public static IntPtr[] Children(IntPtr parent) {
        var list = new System.Collections.Generic.List<IntPtr>();
        EnumChildWindows(parent, (h, l) => { list.Add(h); return true; }, IntPtr.Zero);
        return list.ToArray();
    }
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr handle, int command);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr handle, IntPtr after,
        int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern void SwitchToThisWindow(IntPtr handle, bool alt);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flag, uint dx, uint dy,
        uint data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr handle, out RECT rect);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr handle, uint message,
        IntPtr wParam, IntPtr lParam);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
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
    public static void Close(IntPtr handle) { PostMessage(handle, 0x0010, IntPtr.Zero, IntPtr.Zero); }
}
'@
}

# UIA and user32 must agree on physical pixels for the click to land.
[SettingsWindowProbe]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null

# The XAML content lives in a child window of the top-level one, so the UIA tree is queried
# from that child (as tests/osc7501.ps1 does); the top-level window itself exposes only a
# handful of panes.
function Get-ContentWindow([IntPtr]$handle) {
    $best = $handle
    $bestCount = 0
    foreach ($child in [SettingsWindowProbe]::Children($handle)) {
        try {
            $root = [System.Windows.Automation.AutomationElement]::FromHandle($child)
            if (-not $root) { continue }
            $count = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                [System.Windows.Automation.Condition]::TrueCondition).Count
            if ($count -gt $bestCount) { $bestCount = $count; $best = $child }
        }
        catch {
            # A child that cannot be inspected is simply not the content window.
        }
    }
    return $best
}

function Get-AutomationRoot([IntPtr]$handle) {
    return [System.Windows.Automation.AutomationElement]::FromHandle((Get-ContentWindow $handle))
}

# Every top-level window this process owns, with its title and handle.
function Get-ProcessWindows([int]$processId) {
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ProcessIdProperty, $processId)
    $found = [System.Windows.Automation.AutomationElement]::RootElement.FindAll(
        [System.Windows.Automation.TreeScope]::Children, $condition)
    $windows = @()
    foreach ($element in $found) {
        $windows += [pscustomobject]@{
            Name = $element.Current.Name
            Handle = [IntPtr]$element.Current.NativeWindowHandle
        }
    }
    return $windows
}

function Get-SettingsWindows([int]$processId) {
    return @(Get-ProcessWindows $processId | Where-Object { $_.Name -eq 'Settings' })
}

# What the check saw instead, so a failure names the window rather than just its absence.
function Write-WindowDump([int]$processId) {
    $names = @(Get-ProcessWindows $processId | ForEach-Object { "'$($_.Name)'" })
    Write-Host "      top-level windows: $($names -join ', ')"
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

function Focus-Window([IntPtr]$handle) {
    return [SettingsWindowProbe]::ForceForeground($handle)
}

# Synthetic keys only reach an activated window here, and the first chord after launch can
# miss while the pane is still wiring its shell. Every step re-activates and retries.
function Open-Settings([IntPtr]$handle, [int]$processId) {
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        $null = Focus-Window $handle
        # The foreground switch lands a moment after the call; a chord sent in that gap goes
        # to whatever still owns the keyboard.
        Start-Sleep -Milliseconds 500
        [System.Windows.Forms.SendKeys]::SendWait('^,')
        for ($wait = 0; $wait -lt 12; $wait++) {
            Start-Sleep -Milliseconds 300
            if (@(Get-SettingsWindows $processId).Count -gt 0) { return $true }
        }
    }
    return $false
}

function Wait-SettingsWindowCount([int]$processId, [int]$expected) {
    for ($attempt = 1; $attempt -le 8; $attempt++) {
        if (@(Get-SettingsWindows $processId).Count -eq $expected) { return $true }
        Start-Sleep -Milliseconds 400
    }
    return $false
}

$scratch = Join-Path $env:TEMP ("gui-settings-window-" + $PID)
New-Item -ItemType Directory -Force -Path $scratch | Out-Null
$scratchConfig = Join-Path $scratch 'config'
# No close prompt: the check closes the terminal window on purpose, and the shell it runs
# is sitting at a prompt rather than running a command.
[IO.File]::WriteAllText($scratchConfig, "confirm-close-surface = false`n")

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
    [SettingsWindowProbe]::Click($handle)
    Start-Sleep -Milliseconds 600

    $tabsBefore = Get-TabCount $handle
    if ($tabsBefore -lt 1) {
        Write-Host 'SKIP: the tab chips are not exposed by UI Automation here'
        exit 2
    }

    if (-not (Open-Settings $handle $process.Id)) {
        Write-Host 'FAIL: Ctrl+, did not open a settings window'
        Write-WindowDump $process.Id
        $failed = $true
    }
    else {
        # @(): a single match comes back as one object, whose .Count is empty in this shell.
        $settings = @(Get-SettingsWindows $process.Id)
        if ($settings.Count -ne 1) {
            Write-Host "FAIL: Ctrl+, opened $($settings.Count) settings windows, expected 1"
            $failed = $true
        }
        elseif ($settings[0].Handle -eq $handle) {
            Write-Host 'FAIL: the settings window is the terminal window itself'
            $failed = $true
        }
        if ((Get-TabCount $handle) -ne $tabsBefore) {
            Write-Host "FAIL: opening settings left $(Get-TabCount $handle) tabs, expected $tabsBefore"
            $failed = $true
        }

        # A setting is not toggled here on purpose: every save goes to %APPDATA%\gui\config
        # (Config.SaveValue always writes ConfigFile(), whatever --config-file named), so a
        # switch would edit the user's own config to prove a path this check does not own.

        # A second request reuses the window instead of opening another one.
        $null = Focus-Window $handle
        Start-Sleep -Milliseconds 500
        [System.Windows.Forms.SendKeys]::SendWait('^,')
        if (-not (Wait-SettingsWindowCount $process.Id 1)) {
            $remaining = @(Get-SettingsWindows $process.Id).Count
            Write-Host "FAIL: a second Ctrl+, left $remaining settings windows, expected 1"
            $failed = $true
        }

        # A process-wide change driven from the terminal window must not raise the settings
        # window: its page rebuild hands focus back to a control inside it, and focusing a
        # background window activates it. Ctrl+Shift+, reloads the config and broadcasts the
        # reload to every window, without writing anything to the file. The reload also has to
        # keep the --language=en launch flag: a settings window that reloads without it would
        # switch the whole process to the system language and the tab chips would lose their
        # English automation names.
        $null = Focus-Window $handle
        Start-Sleep -Milliseconds 500
        if ([SettingsWindowProbe]::GetForegroundWindow() -ne $handle) {
            Write-Host 'SKIP: the foreground did not move to the terminal window; reload check skipped'
        }
        else {
            [System.Windows.Forms.SendKeys]::SendWait('^+,')
            Start-Sleep -Milliseconds 1500
            $foreground = [SettingsWindowProbe]::GetForegroundWindow()
            if ($foreground -ne $handle) {
                $settingsHandles = @(Get-SettingsWindows $process.Id | ForEach-Object { $_.Handle })
                Write-Host "FAIL: a reload in the terminal window raised another window (foreground $foreground, terminal $handle, settings $settingsHandles)"
                $failed = $true
            }
            $tabsAfterReload = Get-TabCount $handle
            if ($tabsAfterReload -ne $tabsBefore) {
                Write-Host "FAIL: a reload in the terminal window left $tabsAfterReload tabs, expected $tabsBefore (the launch overrides were dropped)"
                $failed = $true
            }
        }

        # Closing the settings window leaves the terminal window and its shells alone.
        if ($settings.Count -eq 1) { [SettingsWindowProbe]::Close($settings[0].Handle) }
        if (-not (Wait-SettingsWindowCount $process.Id 0)) {
            Write-Host 'FAIL: the settings window did not close'
            $failed = $true
        }
        if ((Get-TabCount $handle) -ne $tabsBefore) {
            Write-Host "FAIL: closing settings left $(Get-TabCount $handle) tabs, expected $tabsBefore"
            $failed = $true
        }
        $process.Refresh()
        if ($process.HasExited) {
            Write-Host 'FAIL: closing the settings window took the process down'
            $failed = $true
        }

        # The last terminal window closing takes the settings window with it: otherwise the
        # process would stay alive with nothing but a settings window on screen.
        if (Open-Settings $handle $process.Id) {
            [SettingsWindowProbe]::Close($handle)
            $exited = $false
            try { $process.WaitForExit(10000) | Out-Null; $exited = $process.HasExited }
            catch { $exited = $false }
            if (-not $exited) {
                Write-Host 'FAIL: the process stayed alive after the last terminal window closed'
                $failed = $true
            }
            elseif (@(Get-SettingsWindows $process.Id).Count -ne 0) {
                Write-Host 'FAIL: the settings window outlived the last terminal window'
                $failed = $true
            }
        }
        else {
            Write-Host 'FAIL: settings could not be reopened for the shutdown check'
            $failed = $true
        }
    }

    if (-not $failed) {
        Write-Host 'PASS: settings opens in its own window, reuses it, and leaves the terminal alone'
    }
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
