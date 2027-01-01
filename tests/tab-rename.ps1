<#
.SYNOPSIS
    The tab menu's Rename row opens the tab title prompt, prefilled, and pins the value.

.DESCRIPTION
    Changing a tab title goes through the same ContentDialog as the window title: the tab
    menu's Rename row (and the palette's Change Tab Title row, which runs the same action)
    opens a text prompt holding the title the chip shows, and the value typed there pins the
    chip. This pins that path from the outside: right-click the chip, run Rename, read the
    prompt's edit box back through UI Automation, set a new title and press OK, then read
    the chip back.

    The window starts with its own config (language = en, the default files dropped), so the
    user's own config cannot change the labels and the UI Automation names stay stable.

    Exit code 0 when the prompt holds the current title and the chip takes the new one, 1
    otherwise.

.EXAMPLE
    ./tests/tab-rename.ps1 -Exe 'D:\Programs\Gui\Gui.exe'

.EXAMPLE
    ./tests/tab-rename.ps1 -KeepArtifacts -KeepWindow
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
if (-not ('TabRenameNative' -as [type])) {
Add-Type @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class TabRenameNative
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
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after,
        int x, int y, int cx, int cy, uint flags);
    // The click point is measured, so the window has to be the one on top there.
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
    [DllImport("user32.dll")] private static extern int GetSystemMetrics(int index);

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

    public static void RightClickAbsolute(int x, int y)
    {
        MoveAbsolute(x, y);
        var down = new INPUT { type = 0 };
        down.u.mi.dwFlags = 0x0008;
        SendInput(1, new[] { down }, Marshal.SizeOf(typeof(INPUT)));
        var up = new INPUT { type = 0 };
        up.u.mi.dwFlags = 0x0010;
        SendInput(1, new[] { up }, Marshal.SizeOf(typeof(INPUT)));
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int x; public int y; }
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    public static int ProcessAt(int x, int y)
    {
        uint pid;
        GetWindowThreadProcessId(WindowFromPoint(new POINT { x = x, y = y }), out pid);
        return (int)pid;
    }
}
'@
}

$work = Join-Path $env:TEMP ('gui-tabrename-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$tempDir = Join-Path $work 'temp'
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

# English labels keep the UI Automation names stable, and dropping the default files keeps
# the user's own config out of the run.
$config = Join-Path $work 'config'
Set-Content -Path $config -Encoding utf8 -Value @(
    'language = en',
    'window-save-state = never'
)

# ---------------- ui automation ----------------

# The XAML content lives in a child window of the top-level one, so the element with the
# most descendants is the one to search.
function Get-ContentWindow([IntPtr]$Handle) {
    $best = $Handle
    $bestCount = 0
    foreach ($candidate in @($Handle) + [TabRenameNative]::Children($Handle)) {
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

# The clicks land on measured screen points, so the window has to be on top there again;
# a SetWindowPos made right after the handle appeared can be undone when the window shows.
function Show-Chip([IntPtr]$Handle, [int]$X, [int]$Y, [int]$ProcessId) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        [TabRenameNative]::TopMost($Handle)
        [void][TabRenameNative]::SetForegroundWindow($Handle)
        if ([TabRenameNative]::ProcessAt($X, $Y) -eq $ProcessId) { return $true }
        Start-Sleep -Milliseconds 150
    } while ($watch.Elapsed.TotalSeconds -lt 3)
    return $false
}

function Get-Chip([IntPtr]$Handle) {
    foreach ($element in (Get-Root $Handle).FindAll([System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition)) {
        try {
            $current = $element.Current
            if (-not $current.Name) { continue }
            if ($current.Name -notmatch '^(Tab: |标签页: )') { continue }
            if ($current.BoundingRectangle.Width -lt 40) { continue }   # a collapsed node, not a chip
            return $element
        } catch { }
    }
    return $null
}

# The chip's automation name is the tab title with a prefix that depends on the language.
function Get-ChipTitle($chip) {
    return ($chip.Current.Name -replace '^(Tab: |标签页: )', '')
}

# The prompt's edit box is the wide Edit control (the palette's search box is narrow and
# empty, and the IME host's box is invisible).
function Get-PromptBox([IntPtr]$Handle) {
    foreach ($element in (Get-Root $Handle).FindAll([System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition)) {
        try {
            $current = $element.Current
            if ($current.ControlType -ne [System.Windows.Automation.ControlType]::Edit) { continue }
            if ($current.BoundingRectangle.Width -lt 200) { continue }
            return $element
        } catch { }
    }
    return $null
}

function Find-Button([IntPtr]$Handle, [string]$pattern) {
    foreach ($element in (Get-Root $Handle).FindAll([System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition)) {
        try {
            if ($element.Current.ControlType -ne [System.Windows.Automation.ControlType]::Button) { continue }
            if ($element.Current.Name -notmatch $pattern) { continue }
            return $element
        } catch { }
    }
    return $null
}

function Invoke-RenameRow([IntPtr]$Handle) {
    foreach ($item in (Get-Root $Handle).FindAll([System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition)) {
        try {
            if ($item.Current.ControlType -ne [System.Windows.Automation.ControlType]::MenuItem) { continue }
            if ($item.Current.Name -notmatch '^(Rename Tab|重命名标签页)$') { continue }
            $item.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
            return $item.Current.Name
        } catch { }
    }
    return $null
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

[TabRenameNative]::TopMost($hwnd)
[void][TabRenameNative]::SetForegroundWindow($hwnd)

$failed = $false
$ui = $null
try {
    $ui = Wait-Until ($TimeoutSeconds * 1000) { Get-Root $hwnd }
    if (-not $ui) { throw 'the window has no UI Automation element' }

    # The pane ignores presses until its shell is wired up, so wait for the title to leave
    # its start-up value instead of guessing a sleep; a title that never changes just costs
    # the wait.
    $startName = $ui.Current.Name
    $null = Wait-Until ([Math]::Max(4000, $TimeoutSeconds * 500)) {
        (Get-Root $hwnd).Current.Name -ne $startName
    }
    Start-Sleep -Milliseconds 300

    $chip = Wait-Until 5000 { Get-Chip $hwnd }
    if (-not $chip) { throw 'no tab chip found' }
    # The title starts as the shell's name and turns into the working directory once OSC 7
    # arrives; the rename prompt prefills from the title when it opens, so read the title
    # only once it has stopped changing instead of catching the switch midway.
    $title = Get-ChipTitle $chip
    $deadline = [DateTime]::UtcNow.AddSeconds(8)
    while ([DateTime]::UtcNow -lt $deadline) {
        Start-Sleep -Milliseconds 700
        $live = Get-Chip $hwnd
        if (-not $live) { continue }
        $now = Get-ChipTitle $live
        if ($now -and $now -eq $title) { $chip = $live; break }
        $chip = $live
        $title = $now
    }

    # 1. The tab menu's Rename row opens the prompt, prefilled with the title on the chip.
    $rect = $chip.Current.BoundingRectangle
    $x = [int]($rect.X + $rect.Width / 2)
    $y = [int]($rect.Y + $rect.Height / 2)
    if (-not (Show-Chip $hwnd $x $y $process.Id)) {
        throw "the chip at ($x,$y) is covered by another window"
    }

    $invoked = $null
    $deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
    while (-not $invoked -and [DateTime]::UtcNow -lt $deadline) {
        $null = Show-Chip $hwnd $x $y $process.Id
        [TabRenameNative]::RightClickAbsolute($x, $y)
        $invoked = Wait-Until 1200 { Invoke-RenameRow $hwnd }
        if (-not $invoked) { Start-Sleep -Milliseconds 400 }
    }
    if (-not $invoked) { throw 'the tab menu never offered its Rename row' }

    $box = Wait-Until 4000 { Get-PromptBox $hwnd }
    if (-not $box) { throw 'the rename prompt never appeared' }
    $initial = $box.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value
    if ($initial -ne $title) {
        throw "the prompt opened with '$initial', not the chip's '$title'"
    }

    # 2. The value typed into the prompt pins the chip.
    $pinned = 'tab rename regression'
    $box.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($pinned)
    $ok = Wait-Until 2000 { Find-Button $hwnd '^(OK|确定)$' }
    if (-not $ok) { throw 'the prompt has no OK button' }
    $ok.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()

    $renamed = Wait-Until 5000 { $c = Get-Chip $hwnd; if ($c -and (Get-ChipTitle $c) -eq $pinned) { $c } }
    if (-not $renamed) {
        $live = Get-Chip $hwnd
        $shown = if ($live) { Get-ChipTitle $live } else { '(no chip)' }
        throw "the chip still shows '$shown' after the prompt committed '$pinned'"
    }

    # 3. An empty value hands the title back to the shell.
    $rect = $renamed.Current.BoundingRectangle
    $x = [int]($rect.X + $rect.Width / 2)
    $y = [int]($rect.Y + $rect.Height / 2)
    $null = Wait-Until 2000 {
        $null = Show-Chip $hwnd $x $y $process.Id
        [TabRenameNative]::RightClickAbsolute($x, $y)
        Invoke-RenameRow $hwnd
    }
    $box = Wait-Until 4000 { Get-PromptBox $hwnd }
    if (-not $box) { throw 'the second rename prompt never appeared' }
    $box.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue('')
    $ok = Wait-Until 2000 { Find-Button $hwnd '^(OK|确定)$' }
    if (-not $ok) { throw 'the second prompt has no OK button' }
    $ok.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()

    $restored = Wait-Until 5000 { $c = Get-Chip $hwnd; if ($c -and (Get-ChipTitle $c) -ne $pinned) { $c } }
    if (-not $restored) { throw "an empty title left the chip pinned to '$pinned'" }

    Write-Host 'PASS: the tab menu rename prompt holds the current title and pins the new one'
} catch {
    Write-Host "FAIL: $($_.Exception.Message)"
    if ($ui) {
        $shot = Join-Path $work 'tab-rename.png'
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
# not just the prompt.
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
