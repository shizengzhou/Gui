<#
.SYNOPSIS
    A hovered chrome button returns to rest when the window is deactivated.

.DESCRIPTION
    A hovered chip can stay lit with no PointerExited to clear it: deactivating the window,
    or a pointer that hops onto a native child window (the caption drag bars) after a click,
    both lose the exit. The new-tab button was the visible case. The workspace clears every
    hovered face from WM_ACTIVATE and sweeps the hovered faces against the real cursor on the
    IME timer. This script pins both from the outside: it samples the pixel inside the New Tab
    button while the pointer hovers it, deactivates the window (or clicks the button and jumps
    onto the drag band), and checks the pixel is back to the resting colour.

    The window starts with its own config (language = en, the default files dropped) so the
    button's UI Automation name is stable and the user's config cannot change the chrome.
    Exit code 0 when the chip clears, 1 otherwise.

.EXAMPLE
    ./tests/hover-clear.ps1 -Exe 'D:\Programs\Gui\Gui.exe'

.EXAMPLE
    ./tests/hover-clear.ps1 -KeepArtifacts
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

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing, System.Windows.Forms
if (-not ('HoverNative' -as [type])) {
Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class HoverNative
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
    // SetForegroundWindow is refused while another process owns the foreground; sharing its
    // input queue for the call lets the window take it, and the window has to be on top so
    // the measured pixels show it rather than whatever was covering it.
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

    public static void ClickAbsolute(int x, int y)
    {
        MoveAbsolute(x, y);
        var down = new INPUT { type = 0 };
        down.u.mi.dwFlags = 0x0002; // LEFTDOWN
        SendInput(1, new[] { down }, Marshal.SizeOf(typeof(INPUT)));
        var up = new INPUT { type = 0 };
        up.u.mi.dwFlags = 0x0004; // LEFTUP
        SendInput(1, new[] { up }, Marshal.SizeOf(typeof(INPUT)));
    }

    [DllImport("user32.dll")] private static extern int GetSystemMetrics(int index);
}
"@
}

$work = Join-Path $env:TEMP ('gui-hover-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$tempDir = Join-Path $work 'temp'
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

$config = Join-Path $work 'config'
Set-Content -Path $config -Encoding utf8 -Value @(
    'language = en',
    'window-save-state = never'
)

function Get-UiWindow([int]$processId) {
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ProcessIdProperty, $processId)
    return [System.Windows.Automation.AutomationElement]::RootElement.FindFirst(
        [System.Windows.Automation.TreeScope]::Children, $condition)
}

function Find-ElementByName($root, [string]$name) {
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, $name)
    return $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
}

# One "Close Tab" button per chip, so the count tracks how many tabs are open.
function Get-TabCount($root) {
    $condition = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, 'Close Tab')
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

# The colour of one physical pixel, as RRGGBB.
function Get-Pixel([int]$x, [int]$y) {
    $bitmap = New-Object System.Drawing.Bitmap 1, 1
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size 1, 1))
    $graphics.Dispose()
    $color = $bitmap.GetPixel(0, 0)
    $bitmap.Dispose()
    return ('{0:X2}{1:X2}{2:X2}' -f $color.R, $color.G, $color.B)
}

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

$null = [HoverNative]::ForceForeground($hwnd)
Start-Sleep -Milliseconds 1500

$failed = $false
$form = $null
try {
    $ui = Wait-Until ($TimeoutSeconds * 1000) { Get-UiWindow $process.Id }
    if (-not $ui) { throw 'the window has no UI Automation element' }

    $window = $ui.Current.BoundingRectangle
    $newTab = Wait-Until 5000 { Find-ElementByName $ui 'New Tab' }
    if (-not $newTab) { throw 'no New Tab button' }
    $rect = $newTab.Current.BoundingRectangle
    # Inside the chip but away from the glyph: the fill is the state this check reads.
    $probeX = [int]$rect.X + 4
    $probeY = [int]($rect.Y + $rect.Height / 2)

    # Park the pointer in the terminal so the resting colour is sampled without hover.
    [HoverNative]::MoveAbsolute([int]($window.X + $window.Width / 2), [int]($window.Y + $window.Height * 0.5))
    Start-Sleep -Milliseconds 600
    $resting = Get-Pixel $probeX $probeY

    [HoverNative]::MoveAbsolute([int]($rect.X + $rect.Width / 2), [int]($rect.Y + $rect.Height / 2))
    Start-Sleep -Milliseconds 600
    $hovered = Get-Pixel $probeX $probeY
    if ($hovered -eq $resting) {
        throw "the hover chip never appeared (pixel $hovered)"
    }

    # Deactivating raises no PointerExited for the button; the chip must clear anyway.
    $form = New-Object System.Windows.Forms.Form
    $form.Show()
    $null = [HoverNative]::ForceForeground($form.Handle)
    Start-Sleep -Milliseconds 600
    $cleared = Get-Pixel $probeX $probeY
    if ($cleared -ne $resting) {
        throw "the hover chip stayed after deactivation (pixel $cleared, resting $resting)"
    }

    # The second path: click the button (a tab opens) and jump straight onto the native drag
    # band. That hop can lose the pointer exit the same way; the timer sweep must clear it.
    $form.Close()
    $form.Dispose()
    $form = $null
    Start-Sleep -Milliseconds 400
    if (-not [HoverNative]::ForceForeground($hwnd)) { throw 'could not bring the window to the foreground' }

    # The click has to land as a click: if the window was not active it only activates, the
    # tab never opens, and the move below would exercise the ordinary pointer-exit path. The
    # jump follows the click with no pause: the lost exit is a race with the click's own
    # state and the strip rebuild, so a settled window does not reproduce it.
    $tabsBefore = Get-TabCount $ui
    # Enter the button again under an active window: the deactivation above dropped its hover
    # without the pointer leaving, and without a fresh PointerEntered the click would take a
    # different path than a person's.
    [HoverNative]::MoveAbsolute([int]($window.X + $window.Width / 2), [int]($window.Y + $window.Height * 0.5))
    Start-Sleep -Milliseconds 400
    [HoverNative]::MoveAbsolute([int]($rect.X + $rect.Width / 2), [int]($rect.Y + $rect.Height / 2))
    Start-Sleep -Milliseconds 400
    [HoverNative]::ClickAbsolute([int]($rect.X + $rect.Width / 2), [int]($rect.Y + $rect.Height / 2))
    [HoverNative]::MoveAbsolute([int]$rect.X - 120, $probeY)
    Start-Sleep -Milliseconds 900
    if ((Get-TabCount $ui) -le $tabsBefore) { throw 'the click on New Tab did not open a tab' }
    $afterJump = Get-Pixel $probeX $probeY
    if ($afterJump -ne $resting) {
        throw "the hover chip stayed after a click and a jump onto the drag band (pixel $afterJump, resting $resting)"
    }

    Write-Host "PASS: the hover chip clears on deactivation and after a click onto the drag band (resting $resting, hovered $hovered)"
} catch {
    Write-Host "FAIL: $($_.Exception.Message)"
    $failed = $true
} finally {
    if ($form) {
        $null = [HoverNative]::ForceForeground($hwnd)
        $form.Close()
        $form.Dispose()
    }
    if ($process.HasExited) {
        if (-not $failed) { Write-Host 'FAIL: Gui exited during the check' }
        $failed = $true
    } else {
        Stop-Process -Id $process.Id -Force
        $null = $process.WaitForExit(5000)
    }
}

if (-not $failed) {
    if (-not $KeepArtifacts) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
    exit 0
}

Write-Host "FAIL: artifacts in $work"
exit 1
