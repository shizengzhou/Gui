<#
.SYNOPSIS
    Release-side performance check for the GUI process: cold start, shell readiness, idle CPU
    and private memory.

.DESCRIPTION
    Release-side performance check for the GUI process: cold start, shell readiness, idle CPU
    and private memory, plus a churn pass that prices a pane and checks what several panes do
    to the idle timers.

    The headless harness (tests/Gui.PerfTests) covers the libghostty-vt hot path. This script
    covers what only a real window can show: Windows App SDK start-up, XAML layout, the shell
    hand-off, the idle timers (caret blink, IME anchor) and the pane lifecycle.

    Every measured window starts the app with "--no-session-save --language=en -e cmd.exe":
    a saved session must neither change the numbers nor be overwritten by the measurement
    itself, and the pane action names UI Automation looks up stay English on any system.

    Tabs are opened through the CLI ("gui +new-tab -e cmd.exe", which pins every tab to the
    window's shell instead of the configured "new-tab-profile"). The split pass drives the pane header
    buttons through UI Automation; when the automation tree does not expose them (a service
    or non-interactive desktop can hide the window's content) that pass is skipped and says
    so rather than failing the run.

    The churn phases ask the app to collect garbage (a "gc" request on its control pipe)
    before every reading they report. Without that, closed panes' XAML trees and wrappers
    that were merely waiting for the next Gen2 GC counted as retained memory, so the figure
    moved with GC timing instead of with a real leak. The split pass therefore measures two
    equal open/close rounds, collecting before each reading: a leak adds its panes again,
    while GC lag and the allocator's high-water mark do not.

    Run it on an idle machine, with no other Gui.exe open, and compare against a baseline
    recorded on the same machine:

        ./tests/perf-gui.ps1 -Save
        ./tests/perf-gui.ps1

    Both the build and the measured binary follow the host architecture: ARM64 builds and
    measures the win-arm64 binary, x64 builds and measures win-x64. -Platform overrides the
    detection, and -Exe overrides the binary (the platform is then read from its path).

    Exit code 1 means a metric moved further than the tolerance. A build is done first unless
    -NoBuild is passed; close any running Gui.exe before that.
#>
[CmdletBinding()]
param(
    [string]$Exe = "",
    [ValidateSet('x64', 'ARM64')][AllowEmptyString()][string]$Platform = "",
    [int]$Runs = 3,
    [int]$IdleSeconds = 10,
    [int]$ChurnTabs = 10,
    [int]$ChurnSplits = 4,
    [switch]$SkipChurn,
    [switch]$NoBuild,
    [switch]$Save,
    [string]$BaselinePath = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Get-SystemPlatform {
    # OSArchitecture is the OS's, not this process's: a 32-bit or emulated PowerShell sees
    # the same value, whereas PROCESSOR_ARCHITECTURE would report the process architecture.
    # The type is missing on older Windows PowerShell, so fall back to the env variables;
    # PROCESSOR_ARCHITEW6432, when set, holds the OS architecture behind a WOW64 process.
    try {
        $osArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
        if ($osArch -eq [System.Runtime.InteropServices.Architecture]::Arm64) { return 'ARM64' }
        if ($osArch -eq [System.Runtime.InteropServices.Architecture]::X64) { return 'x64' }
    } catch { }
    $arch = $env:PROCESSOR_ARCHITEW6432
    if ([string]::IsNullOrEmpty($arch)) { $arch = $env:PROCESSOR_ARCHITECTURE }
    if ($arch -match 'ARM64') { return 'ARM64' }
    return 'x64'
}

function Get-PlatformFromExe([string]$path) {
    if ($path -match '(?:^|[\\/])(?:win-arm64|ARM64)(?:[\\/]|$)') { return 'ARM64' }
    if ($path -match '(?:^|[\\/])win-x64(?:[\\/]|$)') { return 'x64' }
    return ''
}

$targetPlatform = $Platform
if ([string]::IsNullOrEmpty($targetPlatform)) { $targetPlatform = Get-PlatformFromExe $Exe }
if ([string]::IsNullOrEmpty($targetPlatform)) { $targetPlatform = Get-SystemPlatform }
$rid = if ($targetPlatform -eq 'ARM64') { 'win-arm64' } else { 'win-x64' }

if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $root "windows/Gui/bin/$targetPlatform/Release/net10.0-windows10.0.19041.0/$rid/Gui.exe"
}
# A machine that can run both (ARM64 with x64 emulation) must not compare one architecture
# against a baseline recorded by the other. Keep the original name for x64 so existing
# per-machine baselines keep working.
$baselinePath = if ([string]::IsNullOrEmpty($BaselinePath)) {
    if ($targetPlatform -eq 'ARM64') { Join-Path $PSScriptRoot 'perf-gui-arm64-baseline.json' }
    else { Join-Path $PSScriptRoot 'perf-gui-baseline.json' }
} else { $BaselinePath }

$Tolerance = [ordered]@{ startup = 0.50; shell = 0.50; idleCpu = 1.00; privateMb = 0.25 }

# Churn limits are absolute rather than baseline-relative: they exist to catch a pane that
# costs far more than a terminal should, and a close path that never gives memory back.
# splitRetainedMb is the growth between two equal open/close rounds, each read after the
# app collected garbage: a close path that keeps a pane alive adds that pane again on the
# second round, while GC lag and the allocator's high-water mark do not.
$Limits = [ordered]@{ tabMb = 8.0; idleCpuTabs = 2.0; paneMb = 8.0; splitRetainedMb = 6.0 }

# Waits until the process has been quiet for a few consecutive samples, so start-up work
# (GPU, glyph cache, theme brushes) is never mistaken for idle cost. Capped so a busy app
# still gets measured instead of stalling the run.
function Wait-Quiet([Diagnostics.Process]$process, [double]$quotaSeconds = 0.005,
    [int]$quietTicks = 2, [double]$capSeconds = 20) {
    $settle = [Diagnostics.Stopwatch]::StartNew()
    $quiet = 0
    $process.Refresh()
    $previous = $process.TotalProcessorTime
    while ($settle.Elapsed.TotalSeconds -lt $capSeconds -and $quiet -lt $quietTicks) {
        Start-Sleep -Milliseconds 500
        $process.Refresh()
        $used = ($process.TotalProcessorTime - $previous).TotalSeconds
        $previous = $process.TotalProcessorTime
        if ($used -lt $quotaSeconds) { $quiet++ } else { $quiet = 0 }
    }
}

$existing = Get-Process -Name Gui -ErrorAction SilentlyContinue
if ($existing) {
    throw "Gui.exe is already running (pid $($existing[0].Id)); close it before measuring."
}

if (-not $NoBuild) {
    Write-Host "building Release $targetPlatform..."
    & dotnet build (Join-Path $root 'windows/Gui/Gui.csproj') -c Release -p:Platform=$targetPlatform -v q --nologo
    if ($LASTEXITCODE -ne 0) { throw "build failed ($LASTEXITCODE)" }
}

function Measure-Run {
    $process = Start-Process -FilePath $Exe -ArgumentList '--no-session-save', '--language=en', '-e', 'cmd.exe' -PassThru
    try {
        $watch = [Diagnostics.Stopwatch]::StartNew()

        $process.Refresh()
        while ($process.MainWindowHandle -eq 0 -and $watch.Elapsed.TotalSeconds -lt 30) {
            Start-Sleep -Milliseconds 25
            $process.Refresh()
        }
        $startup = $watch.Elapsed.TotalSeconds

        $shell = $null
        while ($watch.Elapsed.TotalSeconds -lt 30) {
            $shell = Get-CimInstance Win32_Process -Filter "ParentProcessId=$($process.Id)" -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -match '^(pwsh|powershell|cmd|bash|wsl)\.exe$' } |
                Select-Object -First 1
            if ($shell) { break }
            Start-Sleep -Milliseconds 100
        }
        $shellReady = $watch.Elapsed.TotalSeconds

        # Let the first prompt and the theme settle before sampling idle cost.
        Wait-Quiet $process
        $process.Refresh()
        $cpu0 = $process.TotalProcessorTime
        $idleWatch = [Diagnostics.Stopwatch]::StartNew()
        Start-Sleep -Seconds $IdleSeconds
        $process.Refresh()
        $idleCpu = 100.0 * ($process.TotalProcessorTime - $cpu0).TotalSeconds / $idleWatch.Elapsed.TotalSeconds

        [pscustomobject]@{
            startup  = [math]::Round($startup, 2)
            shell    = [math]::Round($shellReady, 2)
            idleCpu  = [math]::Round($idleCpu, 2)
            privateMb = [math]::Round($process.PrivateMemorySize64 / 1MB, 1)
        }
    }
    finally {
        $process.Refresh()
        if (-not $process.HasExited) {
            $null = $process.CloseMainWindow()
            if (-not $process.WaitForExit(3000)) { Stop-Process -Id $process.Id -Force }
        }
    }
}

# ---------------- churn: what one pane costs, and what closing it gives back ----------------

# WinUI hosts the XAML content in a child window of the top-level one, so the automation tree
# has to be queried from whichever window exposes it. Picking the handle with the most
# descendants also covers builds where the top-level window does carry the content tree.
function Get-AutomationRoot([IntPtr]$handle) {
    $best = $handle
    $bestCount = 0
    foreach ($candidate in @($handle) + [PerfChildWindows]::Children($handle)) {
        try {
            $element = [System.Windows.Automation.AutomationElement]::FromHandle($candidate)
            if (-not $element) { continue }
            $count = $element.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                [System.Windows.Automation.Condition]::TrueCondition).Count
            if ($count -gt $bestCount) { $bestCount = $count; $best = $candidate }
        } catch {
            # A window without a UIA provider is simply not the content window.
        }
    }
    return $best
}

function Find-AutomationButtons([IntPtr]$handle, [string]$name) {
    $root = [System.Windows.Automation.AutomationElement]::FromHandle((Get-AutomationRoot $handle))
    $byName = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::NameProperty, $name)
    $byType = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::Button)
    $both = New-Object System.Windows.Automation.AndCondition($byName, $byType)
    # Every button counts, even one whose rectangle is clipped away: a pane narrowed by a
    # chain of splits can report an empty (or infinite) rect for its header buttons, yet
    # UIA can still invoke them. Filtering those out is what left extra panes open here,
    # and an unclosed pane reads as retained memory after the churn.
    $buttons = @()
    foreach ($item in $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $both)) {
        $buttons += $item
    }
    return ,$buttons
}

function Invoke-AutomationButton($button) {
    $pattern = $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
    $pattern.Invoke()
}

# A pane's header buttons (Split/Close Pane) only exist while the pointer is over the pane,
# so the churn pass parks the cursor inside the window before touching them.
# Add-Type is session-wide: a second run in the same PowerShell session would otherwise fail
# with "the type name 'PerfWindow' already exists".
if (-not ('PerfWindow' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
public struct PerfRect { public int Left; public int Top; public int Right; public int Bottom; }
public static class PerfWindow {
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr handle, out PerfRect rect);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr handle);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr handle, int command);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr handle, IntPtr after,
        int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern void SwitchToThisWindow(IntPtr handle, bool alt);
}
'@
}

# The child windows a top-level one hosts, which is where WinUI puts the XAML content.
if (-not ('PerfChildWindows' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class PerfChildWindows {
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

function Move-CursorIntoWindow([IntPtr]$handle) {
    $rect = New-Object PerfRect
    if (-not [PerfWindow]::GetWindowRect($handle, [ref]$rect)) { return }
    # The pane actions only exist for the window under the pointer. A script started from a
    # terminal may not be allowed to take the foreground, so the window is also raised above
    # the other windows for the duration of the pass; the move then reaches it regardless.
    $topmost = New-Object IntPtr(-1)
    $flags = 0x0001 -bor 0x0002 -bor 0x0040 # no size, no move, show
    [PerfWindow]::ShowWindow($handle, 9) | Out-Null # SW_RESTORE
    [PerfWindow]::SetWindowPos($handle, $topmost, 0, 0, 0, 0, $flags) | Out-Null
    # SetForegroundWindow is refused unless the caller owns the foreground; this switch is
    # the OS path a taskbar click uses and is not subject to that restriction.
    [PerfWindow]::SwitchToThisWindow($handle, $true)
    [PerfWindow]::SetForegroundWindow($handle) | Out-Null
    Start-Sleep -Milliseconds 150
    # Nudge the cursor first: SetCursorPos to the position it already occupies produces no
    # mouse move, and WinUI then never raises PointerEntered to reveal the pane actions.
    $x = [int](($rect.Left + $rect.Right) / 2)
    $y = [int](($rect.Top + $rect.Bottom) / 2)
    [PerfWindow]::SetCursorPos($x - 2, $y - 2) | Out-Null
    Start-Sleep -Milliseconds 60
    [PerfWindow]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 300
}

# The retained numbers are only meaningful after a collection: otherwise they include the
# closed panes' XAML trees and wrappers that are merely waiting for the next Gen2 GC, and a
# real leak is indistinguishable from GC lag. The app answers this on its control pipe.
function Send-AppGc([Diagnostics.Process]$process) {
    $pipeName = "gui-terminal-gui-$($env:USERNAME.ToLowerInvariant())-$($process.SessionId)"
    $pipe = New-Object System.IO.Pipes.NamedPipeClientStream('.', $pipeName,
        [System.IO.Pipes.PipeDirection]::InOut)
    try {
        $pipe.Connect(3000)
        $payload = [Text.Encoding]::UTF8.GetBytes("{`"action`":`"gc`"}`n")
        $pipe.Write($payload, 0, $payload.Length)
        $pipe.Flush()
        $reader = New-Object System.IO.StreamReader($pipe, [Text.Encoding]::UTF8)
        $reply = $reader.ReadLine()
        if ($null -eq $reply -or $reply -notmatch '"ok"\s*:\s*true') {
            throw "the app did not answer the gc request ($reply)"
        }
    }
    finally {
        $pipe.Dispose()
    }
    # Finalizers and the composition layer release their references over the next turns.
    Start-Sleep -Milliseconds 600
}

function Measure-ChurnPhase([ValidateSet('tabs', 'splits')][string]$mode) {
    $cli = Join-Path (Split-Path -Parent $Exe) 'bin/gui.exe'
    if ($mode -eq 'tabs' -and -not (Test-Path $cli)) { throw "CLI not found at $cli" }
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes

    $process = Start-Process -FilePath $Exe -ArgumentList '--no-session-save', '--language=en', '-e', 'cmd.exe' -PassThru
    try {
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $process.Refresh()
        while ($process.MainWindowHandle -eq 0 -and $watch.Elapsed.TotalSeconds -lt 30) {
            Start-Sleep -Milliseconds 25
            $process.Refresh()
        }

        # Shell start-up is CPU work in the app; let it finish before the first reading.
        # The collection drops the start-up wrappers that are already garbage, so the same
        # baseline is reached on every run instead of depending on when a GC landed.
        Wait-Quiet $process 0.02 3 20
        Send-AppGc $process
        $process.Refresh()
        $baseline = $process.PrivateMemorySize64 / 1MB

        $created = 0
        if ($mode -eq 'tabs') {
            # Tabs created through the CLI price the pane, its renderer and its CanvasControl.
            # "-e cmd.exe" pins each tab's shell to the measured window's own; without it the
            # tab would follow "new-tab-profile" and the number would drift with the user's
            # config.
            for ($i = 0; $i -lt $ChurnTabs; $i++) {
                & $cli +new-tab -e cmd.exe | Out-Null
                $created++
                Start-Sleep -Milliseconds 350
            }
            Wait-Quiet $process
        }
        else {
            # The pane header actions only exist once the first frame is built and the
            # pointer is over the surface; retry instead of treating a slow start as a
            # missing feature.
            $split = @()
            for ($attempt = 0; $attempt -lt 12 -and $split.Count -eq 0; $attempt++) {
                Start-Sleep -Milliseconds 250
                $process.Refresh()
                Move-CursorIntoWindow $process.MainWindowHandle
                $split = Find-AutomationButtons $process.MainWindowHandle 'Split Right'
            }
            for ($i = 0; $i -lt $ChurnSplits; $i++) {
                Move-CursorIntoWindow $process.MainWindowHandle
                $split = Find-AutomationButtons $process.MainWindowHandle 'Split Right'
                if ($split.Count -eq 0) { break }
                Invoke-AutomationButton $split[0]
                $created++
                Start-Sleep -Milliseconds 700
            }
            Wait-Quiet $process
        }

        Send-AppGc $process
        $process.Refresh()
        $withExtras = $process.PrivateMemorySize64 / 1MB

        if ($created -le 0) { return $null }

        if ($mode -eq 'tabs') {
            # The extra tabs stay open: this measures their cost and what the idle timers
            # do with several panes, not a close path (closing needs UI Automation, which
            # is attempted by the split phase below).
            $cpu0 = $process.TotalProcessorTime
            $idleWatch = [Diagnostics.Stopwatch]::StartNew()
            Start-Sleep -Seconds 5
            $process.Refresh()
            $idleCpu = 100.0 * ($process.TotalProcessorTime - $cpu0).TotalSeconds /
                $idleWatch.Elapsed.TotalSeconds
            return [ordered]@{
                added   = ($withExtras - $baseline) / $created
                idleCpu = [math]::Round($idleCpu, 2)
                retained = $null
            }
        }

        while ((Find-AutomationButtons $process.MainWindowHandle 'Close Pane').Count -gt 1) {
            Move-CursorIntoWindow $process.MainWindowHandle
            $panes = Find-AutomationButtons $process.MainWindowHandle 'Close Pane'
            Invoke-AutomationButton $panes[$panes.Count - 1]
            Start-Sleep -Milliseconds 500
        }

        Wait-Quiet $process
        # Collect what the closed panes left behind. Without this the figure is dominated
        # by graphs waiting for a Gen2 GC, which made it read ~14 MB for both a leaking and
        # a healthy close path; after a collection a real leak still shows and lag does not.
        Send-AppGc $process
        $process.Refresh()
        $retained1 = $process.PrivateMemorySize64 / 1MB

        # Second round: the same churn once more. What a leak costs is added again, while a
        # GC's lag or the allocator's high-water mark does not grow past the first round.
        # Measuring the growth between equal rounds is what makes the figure stable enough
        # to gate a release.
        for ($i = 0; $i -lt $ChurnSplits; $i++) {
            Move-CursorIntoWindow $process.MainWindowHandle
            $split = Find-AutomationButtons $process.MainWindowHandle 'Split Right'
            if ($split.Count -eq 0) { break }
            Invoke-AutomationButton $split[0]
            Start-Sleep -Milliseconds 700
        }
        Wait-Quiet $process
        while ((Find-AutomationButtons $process.MainWindowHandle 'Close Pane').Count -gt 1) {
            Move-CursorIntoWindow $process.MainWindowHandle
            $panes = Find-AutomationButtons $process.MainWindowHandle 'Close Pane'
            if ($panes.Count -le 1) { break }
            Invoke-AutomationButton $panes[$panes.Count - 1]
            Start-Sleep -Milliseconds 500
        }

        Wait-Quiet $process
        Send-AppGc $process
        $process.Refresh()
        $retained2 = $process.PrivateMemorySize64 / 1MB

        return [ordered]@{
            added    = ($withExtras - $baseline) / $created
            idleCpu  = $null
            retained = $retained2 - $retained1
        }
    }
    finally {
        $process.Refresh()
        if (-not $process.HasExited -and $process.MainWindowHandle -ne 0) {
            # Undo the topmost raise used to reach the pane actions.
            $notTopmost = New-Object IntPtr(-2)
            $flags = 0x0001 -bor 0x0002 -bor 0x0040
            [PerfWindow]::SetWindowPos($process.MainWindowHandle, $notTopmost, 0, 0, 0, 0, $flags) | Out-Null
        }
        if (-not $process.HasExited) {
            $null = $process.CloseMainWindow()
            if (-not $process.WaitForExit(3000)) { Stop-Process -Id $process.Id -Force }
        }
    }
}

$samples = @()
for ($i = 1; $i -le $Runs; $i++) {
    Write-Host "run $i/$Runs..."
    $samples += Measure-Run
}

# Best-of, like the headless harness: a single slow start must not look like a regression.
$result = [ordered]@{
    startup   = ($samples | Measure-Object startup -Minimum).Minimum
    shell     = ($samples | Measure-Object shell -Minimum).Minimum
    idleCpu   = ($samples | Measure-Object idleCpu -Minimum).Minimum
    privateMb = ($samples | Measure-Object privateMb -Minimum).Minimum
}

$churn = $null
if (-not $SkipChurn) {
    try {
        Write-Host 'churn: tabs...'
        $tabs = Measure-ChurnPhase 'tabs'
        Write-Host 'churn: splits...'
        $splits = Measure-ChurnPhase 'splits'
        $churn = [ordered]@{
            tabMb       = $tabs.added
            idleCpuTabs = $tabs.idleCpu
        }
        if ($null -ne $splits) {
            $churn.paneMb = $splits.added
            $churn.splitRetainedMb = $splits.retained
        }
        else {
            Write-Host 'churn: pane actions are not exposed by UI Automation here (split churn skipped)'
        }
    }
    catch {
        Write-Host "churn skipped: $($_.Exception.Message)"
    }
}

Write-Host ''
if (-not $Save -and -not (Test-Path $baselinePath)) {
    Write-Host "no baseline at $baselinePath - run once with -Save on this machine first"
}
Write-Host ('{0,-12} {1,10} {2,10} {3,9}  {4}' -f 'metric', 'value', 'baseline', 'delta', 'status')
$failed = $false
foreach ($name in $result.Keys) {
    $value = $result[$name]
    $expected = $null
    $delta = ''
    $status = 'new'

    if (-not $Save -and (Test-Path $baselinePath)) {
        $baseline = Get-Content $baselinePath -Raw | ConvertFrom-Json
        $expected = $baseline.$name
        if ($null -ne $expected -and $expected -gt 0) {
            $change = ($value - $expected) / $expected
            $delta = '{0:+0.0%;-0.0%}' -f $change
            $regressed = $change -gt $Tolerance[$name]
            $status = if ($regressed) { 'REGRESSED' } else { 'ok' }
            if ($regressed) { $failed = $true }
        }
    }

    Write-Host ('{0,-12} {1,10:0.##} {2,10} {3,9}  {4}' -f $name, $value, $expected, $delta, $status)
}

if ($null -ne $churn) {
    Write-Host ''
    Write-Host ('{0,-16} {1,10} {2,10} {3,9}  {4}' -f 'metric', 'value', 'limit', '', 'status')
    foreach ($name in $churn.Keys) {
        $value = [math]::Round($churn[$name], 2)
        $limit = $Limits[$name]
        $ok = $value -le $limit
        if (-not $ok) { $failed = $true }
        $status = if ($ok) { 'ok' } else { 'OVER' }
        Write-Host ('{0,-16} {1,10:0.##} {2,10} {3,9}  {4}' -f $name, $value, $limit, '', $status)
    }
}

if ($Save) {
    $payload = [ordered]@{
        captured = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        exe = [IO.Path]::GetFileNameWithoutExtension($Exe)
        tolerance = $Tolerance
        startup = $result.startup
        shell = $result.shell
        idleCpu = $result.idleCpu
        privateMb = $result.privateMb
    }
    $payload | ConvertTo-Json | Set-Content -Path $baselinePath -Encoding utf8
    Write-Host ''
    Write-Host "baseline written: $baselinePath"
    exit 0
}

Write-Host ''
if ($failed) { Write-Host 'FAIL: a GUI metric regressed'; exit 1 }
Write-Host 'PASS: GUI metrics are within tolerance'
exit 0
