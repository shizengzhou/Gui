<#
.SYNOPSIS
    A caption drag-bar press closes the pane's right-click menu.

.DESCRIPTION
    The pane's Copy/Paste menu is a MenuFlyout, and its light dismiss never sees a press on
    the caption band: the drag bars are layered child windows with their own window
    procedure, so the press reaches the workspace as WM_NCLBUTTONDOWN instead of the XAML
    input root. The workspace closes the tab, main and new-tab menus from that message; the
    pane's own menu has to be closed the same way. This script pins the pane case the way a
    person sees it: right-click the terminal to open the menu, press the caption band, and
    read the menu through UI Automation.

    The window starts with its own config (language = en, the default files dropped), so the
    user's own config cannot turn the menu off and the UI Automation names stay stable.

    The caption press is a real SendInput click on the native drag band, halfway between the
    tab chips and the caption buttons; the band's vertical centre comes from the Minimize
    button's own UI Automation rect, so the point follows the window DPI.

    Exit code 0 when the menu opens and the caption press closes it, 1 otherwise.

.EXAMPLE
    ./tests/flyout-dismiss.ps1 -Exe 'D:\Programs\Gui\Gui.exe'

.EXAMPLE
    ./tests/flyout-dismiss.ps1 -KeepArtifacts -KeepWindow
#>
[CmdletBinding()]
param(
    [string]$Exe = '',
    [int]$TimeoutSeconds = 20,
    [switch]$KeepArtifacts,
    [switch]$KeepWindow
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $repo 'windows/Gui/bin/x64/Release/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if (-not (Test-Path $Exe)) {
    throw "Gui.exe not found at $Exe; build it or pass -Exe"
}

# The clicks go to whatever sits at that screen point, so a second Gui could take them.
$others = @(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($Exe)) -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path -ne $Exe })
if ($others.Count -gt 0) {
    throw "another Gui is running (PID $($others.Id -join ', ')); close it first"
}

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
if (-not ('FlyoutNative' -as [type])) {
Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class FlyoutNative
{
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after,
        int x, int y, int cx, int cy, uint flags);
    // The clicks go to fixed screen points, so another window must not cover them.
    public static void TopMost(IntPtr hwnd)
    {
        SetWindowPos(hwnd, new IntPtr(-1), 0, 0, 0, 0, 0x0001 | 0x0002);
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

    [StructLayout(LayoutKind.Explicit)]
    public struct INPUTUNION { [FieldOffset(0)] public MOUSEINPUT mi; }

    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT { public uint type; public INPUTUNION u; }

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint count, INPUT[] inputs, int size);

    public static void MoveAbsolute(int x, int y)
    {
        int screenW = GetSystemMetrics(0);
        int screenH = GetSystemMetrics(1);
        var input = new INPUT { type = 0 };
        input.u.mi.dx = screenW <= 1 ? 0 : (int)Math.Round(x * 65535.0 / (screenW - 1));
        input.u.mi.dy = screenH <= 1 ? 0 : (int)Math.Round(y * 65535.0 / (screenH - 1));
        input.u.mi.dwFlags = 0x0001 | 0x8000; // MOVE | ABSOLUTE
        SendInput(1, new[] { input }, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void ClickAbsolute(int x, int y) => Press(0x0002, 0x0004, x, y);
    public static void RightClickAbsolute(int x, int y) => Press(0x0008, 0x0010, x, y);

    private static void Press(uint down, uint up, int x, int y)
    {
        MoveAbsolute(x, y);
        var d = new INPUT { type = 0 };
        d.u.mi.dwFlags = down;
        SendInput(1, new[] { d }, Marshal.SizeOf(typeof(INPUT)));
        var u = new INPUT { type = 0 };
        u.u.mi.dwFlags = up;
        SendInput(1, new[] { u }, Marshal.SizeOf(typeof(INPUT)));
    }

    [DllImport("user32.dll")] private static extern int GetSystemMetrics(int index);
}
"@
}

$work = Join-Path $env:TEMP ('gui-flyout-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$tempDir = Join-Path $work 'temp'
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

# English labels keep the UI Automation names stable, and dropping the default files keeps
# the user's config (a "right-click-action" that hides the menu) out of the run.
$config = Join-Path $work 'config'
Set-Content -Path $config -Encoding utf8 -Value @(
    'language = en',
    'window-save-state = never'
)

# ---------------- ui automation ----------------

function Get-UiWindow([int]$processId) {
    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ProcessIdProperty, $processId)
    return $root.FindFirst([System.Windows.Automation.TreeScope]::Children, $condition)
}

function Find-ElementByName($root, [string]$name) {
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, $name)
    return $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
}

# A MenuFlyout's items hang off the window element; with no menu open the app has none.
function Get-MenuItemCount($root) {
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::MenuItem)
    return $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $condition).Count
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

# Waits for a menu item count at or above a floor (or at or below a ceiling, with -AtMost).
# Returns the count, or $null on timeout: zero is a real answer and must not read as failure.
function Wait-MenuItemCount {
    param($Root, [int]$AtLeast = -1, [int]$AtMost = -1, [int]$Milliseconds)

    $deadline = [DateTime]::UtcNow.AddMilliseconds($Milliseconds)
    while ($true) {
        $count = Get-MenuItemCount $Root
        $ok = ($AtLeast -lt 0 -or $count -ge $AtLeast) -and ($AtMost -lt 0 -or $count -le $AtMost)
        if ($ok) { return $count }
        if ([DateTime]::UtcNow -ge $deadline) { return $null }
        Start-Sleep -Milliseconds 150
    }
}

function Save-Screenshot {
    param($Root, [string]$Path)

    try {
        Add-Type -AssemblyName System.Drawing
        $rect = $Root.Current.BoundingRectangle
        if ($rect.Width -le 0 -or $rect.Height -le 0) { return }
        $bitmap = New-Object System.Drawing.Bitmap ([int]$rect.Width), ([int]$rect.Height)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        $graphics.CopyFromScreen([int]$rect.X, [int]$rect.Y, 0, 0,
            (New-Object System.Drawing.Size ([int]$rect.Width), ([int]$rect.Height)))
        $graphics.Dispose()
        $bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
        $bitmap.Dispose()
    } catch {
        Write-Warning "screenshot failed: $($_.Exception.Message)"
    }
}

# ---------------- the one window ----------------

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

[FlyoutNative]::TopMost($hwnd)
[void][FlyoutNative]::SetForegroundWindow($hwnd)

$failed = $false
$ui = $null
try {
    $ui = Wait-Until ($TimeoutSeconds * 1000) { Get-UiWindow $process.Id }
    if (-not $ui) { throw 'the window has no UI Automation element' }

    # The pane ignores presses until its shell is wired up ("!_ready" in OnPointerPressed),
    # so wait for the title to leave its start-up value instead of guessing a sleep; a
    # title that never changes just costs the wait.
    $startName = $ui.Current.Name
    $null = Wait-Until ([Math]::Max(4000, $TimeoutSeconds * 500)) {
        (Get-UiWindow $process.Id).Current.Name -ne $startName
    }
    Start-Sleep -Milliseconds 300

    $rect = $ui.Current.BoundingRectangle
    if ($rect.Width -le 0 -or $rect.Height -le 0) { throw 'the window has no on-screen rect' }

    # The caption band's vertical centre, read off a caption button instead of assuming a
    # DIP height: UIA rects and MoveAbsolute are both physical pixels.
    $anchor = Wait-Until 3000 { Find-ElementByName $ui 'Minimize' }
    if (-not $anchor) { $anchor = Wait-Until 3000 { Find-ElementByName $ui 'Maximize' } }
    if (-not $anchor) { throw 'no caption button to anchor the drag band on' }
    $anchorRect = $anchor.Current.BoundingRectangle
    $captionX = [int]($rect.X + $rect.Width / 2)
    $captionY = [int]($anchorRect.Y + $anchorRect.Height / 2)

    # A window's caption icon is itself a MenuItem in the tree, so "nothing open" is not
    # zero items; the baseline is whatever is there before the right-click.
    $baseline = Get-MenuItemCount $ui

    # 1. A right-click well inside the terminal grid opens the Copy/Paste/Split menu. The
    #    click is retried: the first one can land while the pane is still starting, and a
    #    press that misses (or dismisses a half-open menu) must not fail the run.
    $paneX = [int]($rect.X + $rect.Width / 2)
    $paneY = [int]($rect.Y + $rect.Height * 0.65)
    $opened = $null
    $deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
    while ($null -eq $opened -and [DateTime]::UtcNow -lt $deadline) {
        [FlyoutNative]::TopMost($hwnd)
        [void][FlyoutNative]::SetForegroundWindow($hwnd)
        [FlyoutNative]::RightClickAbsolute($paneX, $paneY)
        $opened = Wait-MenuItemCount -Root $ui -AtLeast ($baseline + 4) -Milliseconds 600
    }
    if ($null -eq $opened) {
        $count = Get-MenuItemCount $ui
        throw "the pane context menu never opened ($count menu item(s), baseline $baseline); is right-click-action = context-menu?"
    }

    # 2. The drag band is a native child window, so this press never reaches the flyout's
    #    light dismiss; the workspace has to close the menu itself.
    [FlyoutNative]::TopMost($hwnd)
    [void][FlyoutNative]::SetForegroundWindow($hwnd)
    [FlyoutNative]::ClickAbsolute($captionX, $captionY)
    # One item of slack over the baseline: the caption icon's own "System" entry can come
    # and go with activation, and it is not part of the flyout.
    $closed = Wait-MenuItemCount -Root $ui -AtMost ($baseline + 1) -Milliseconds ($TimeoutSeconds * 1000)
    if ($null -eq $closed) {
        $count = Get-MenuItemCount $ui
        throw "the pane context menu stayed open after a caption press ($count menu item(s), baseline $baseline)"
    }

    Write-Host 'PASS: a caption drag-bar press closes the pane context menu'
} catch {
    Write-Host "FAIL: $($_.Exception.Message)"
    if ($ui) {
        $shot = Join-Path $work 'caption-dismiss.png'
        Save-Screenshot -Root $ui -Path $shot
        if (Test-Path $shot) { Write-Host "screenshot: $shot" }
    }
    $failed = $true
} finally {
    if ($process.HasExited) {
        # Started and exited on its own: the run cannot be trusted either way.
        if (-not $failed) { Write-Host 'FAIL: Gui exited during the check' }
        $failed = $true
    } elseif ($KeepWindow) {
        Write-Host "Gui window left open for inspection (PID $($process.Id)); close it before the next run."
        Write-Host "scratch: $work"
    } else {
        Stop-Process -Id $process.Id -Force
        $null = $process.WaitForExit(5000)
    }
}

# The scratch TEMP holds the log this run produced; ERROR lines there mean the app broke,
# not just the menu.
if (Test-Path $log) {
    $errors = @(Get-Content $log | Where-Object { $_ -match '^\S+ \S+ ERROR\b' })
    if ($errors.Count -gt 0) {
        Write-Host 'log errors:'
        $errors | Select-Object -First 8 | ForEach-Object { Write-Host ('  ' + $_) }
        $failed = $true
    }
}

if (-not $failed) {
    if (-not $KeepArtifacts -and -not $KeepWindow) {
        Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
    }
    exit 0
}

Write-Host "FAIL: artifacts in $work"
exit 1
