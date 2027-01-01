<#
.SYNOPSIS
    PTY throughput benchmark for the Gui terminal, modelled on vtebench.

.DESCRIPTION
    Feeds a fixed-size escape-sequence payload through a real Gui pane (over ConPTY) and
    measures how fast the terminal drains it. This is the layer between the two existing
    harnesses: perf-terminals.ps1 (plain ASCII flood, end-to-end) and Gui.PerfTests
    (headless libghostty-vt parse). Scenarios mirror vtebench's benchmarks directory.

    For each scenario x run, Gui is launched with a deterministic pane (-e "cmd /c run.cmd")
    that runs tests/perf-emitter with the chosen scenario, then stays alive (timeout /t 300).
    We poll for its single-line result ("<ms> <bytes>"), then wait for the pane's CPU to go
    flat (the terminal has drained and painted the backlog) and record throughput + drain.

    NOTE (vtebench caveat): like vtebench, this measures only PTY read/parse throughput, not
    frame rate or latency. Do not read the numbers as overall terminal performance.

.PARAMETER Scenario
    One or more of: plain, cursor, sgr, dense, light, scroll, scroll-full, scroll-top,
    scroll-bottom, scroll-top-small, scroll-bottom-small, sync, unicode, or 'all' (default).

.PARAMETER MB
    Megabytes of payload per run (default 64).

.PARAMETER Runs
    Repetitions per scenario (default 3).

.PARAMETER GuiExe
    Path to Gui.exe. Defaults to the repo's bin\x64\Release build, then the installed copy.

.PARAMETER Dat
    Optional path for a gnuplot-compatible .dat file (vtebench style, one block per scenario).

.EXAMPLE
    ./tests/perf-pty.ps1 -MB 8 -Runs 1
    ./tests/perf-pty.ps1 -Scenario unicode,dense -MB 16 -Runs 3 -Dat results.dat
#>
[CmdletBinding()]
param(
    [string[]]$Scenario = @('all'),
    [int]$MB = 64,
    [ValidateRange(1, 20)][int]$Runs = 3,
    [string]$GuiExe = '',
    [string]$Dat = '',
    [int]$MaxSecs = 180,
    [int]$Cols = 80,
    [int]$Rows = 24
)

$ErrorActionPreference = 'Stop'
$allScenarios = @(
    'plain', 'cursor', 'sgr', 'dense', 'light',
    'scroll', 'scroll-full', 'scroll-top', 'scroll-bottom',
    'scroll-top-small', 'scroll-bottom-small', 'sync', 'unicode'
)

function Write-Step($text) { Write-Host "`n==> $text" -ForegroundColor Cyan }
function Write-Detail($text) { Write-Host "    $text" }

# Resolve the requested scenario list.
$wanted = @()
# -File mode passes "a,b,c" as one string; also accept repeated -Scenario switches.
$requested = @()
foreach ($entry in $Scenario) { $requested += ($entry -split ',') }
foreach ($s in $requested) {
    $s = $s.Trim()
    if (-not $s) { continue }
    if ($s -eq 'all') { $wanted = $allScenarios; break }
    if ($allScenarios -notcontains $s) { throw "unknown scenario '$s' (known: $($allScenarios -join ', '))" }
    $wanted += $s
}

$repo = Split-Path -Parent $PSScriptRoot

# ---------------- Win32 (unique type name so perf-terminals.ps1 can coexist) ----------------
$ptSource = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class PtyPerfWin {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    public static List<IntPtr> Visible() {
        var list = new List<IntPtr>();
        EnumWindows((h, l) => {
            if (!IsWindowVisible(h)) return true;
            if (GetWindowTextLength(h) == 0) return true;
            list.Add(h);
            return true;
        }, IntPtr.Zero);
        return list;
    }
    public static uint Pid(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
    public static string Title(IntPtr h) { var sb = new StringBuilder(512); GetWindowText(h, sb, 512); return sb.ToString(); }
}
'@
if (-not ('PtyPerfWin' -as [type])) { Add-Type -TypeDefinition $ptSource }
$Win = 'PtyPerfWin' -as [type]

# ---------------- tools / paths ----------------
Write-Step 'Checking the toolchain'

$emitterProject = Join-Path $PSScriptRoot 'perf-emitter/emit.csproj'
if (-not (Test-Path $emitterProject)) { throw "perf-emitter project not found at $emitterProject" }
$emitExe = Join-Path $PSScriptRoot 'perf-emitter/bin/Release/net10.0/emit.exe'
& dotnet build $emitterProject -c Release -v q --nologo | Out-Null
if ($LASTEXITCODE -ne 0) { throw "emitter build failed ($LASTEXITCODE)" }
Write-Detail "emitter      $emitExe"

if (-not $GuiExe) {
    $candidates = @(
        (Join-Path $repo 'windows/Gui/bin/x64/Release/net10.0-windows10.0.19041.0/win-x64/Gui.exe'),
        (Join-Path $repo 'windows/Gui/bin/x64/Debug/net10.0-windows10.0.19041.0/win-x64/Gui.exe'),
        (Join-Path ${env:ProgramFiles} 'windows/Gui.exe')
    )
    foreach ($c in $candidates) { if (Test-Path $c) { $GuiExe = $c; break } }
}
if (-not $GuiExe -or -not (Test-Path $GuiExe)) { throw "Gui.exe not found - pass -GuiExe" }
Write-Detail "gui          $GuiExe"
Write-Detail "scenarios    $($wanted -join ', ')"
Write-Detail "payload      $MB MB x $Runs run(s), $Cols x $Rows"

# Short, space-free work dir: the run command is pasted/executed through cmd.exe.
$workDir = Join-Path $env:TEMP 'gui-ptybench'
New-Item -ItemType Directory -Force -Path $workDir | Out-Null
Copy-Item (Join-Path (Split-Path -Parent $emitExe) '*') $workDir -Force
$runner = Join-Path $workDir 'emit.exe'

# Gui launch config: maximize for every measured run.
$cfg = Join-Path $workDir 'gui-ptybench-config'
Set-Content -Path $cfg -Value 'maximize = true' -Encoding ascii

# Never kill processes that existed before the benchmark.
$protected = @{}
foreach ($name in 'Gui') {
    Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object { $protected[$_.Id] = $true }
}

# ---------------- helpers ----------------
function Wait-Window([object[]]$before, [int]$timeoutSeconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $timeoutSeconds) {
        foreach ($h in $Win::Visible()) {
            if ($before -contains $h) { continue }
            $owner = Get-Process -Id ([int]$Win::Pid($h)) -ErrorAction SilentlyContinue
            if (-not $owner -or $owner.ProcessName -ne 'Gui') { continue }
            Start-Sleep -Milliseconds 400
            if (-not $Win::IsWindow($h)) { continue }
            $owner.Refresh()
            if ($owner.HasExited) { continue }
            return @{ Handle = $h; Pid = [int]$owner.Id }
        }
        Start-Sleep -Milliseconds 20
    }
    return $null
}

function Close-Gui([IntPtr]$handle, [int]$owner) {
    $Win::PostMessage($handle, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
    Start-Sleep -Milliseconds 1200
    if (-not $protected.ContainsKey($owner)) {
        $p = Get-Process -Id $owner -ErrorAction SilentlyContinue
        if ($p) { Stop-Process -Id $owner -Force -ErrorAction SilentlyContinue }
    }
}

function Remove-Result([string]$path) { if (Test-Path $path) { Remove-Item $path -Force } }

function Get-Median($values) {
    $sorted = @($values | Sort-Object)
    if ($sorted.Count -eq 0) { return 0.0 }
    $mid = [int]($sorted.Count / 2)
    if ($sorted.Count % 2 -eq 1) { return [double]$sorted[$mid] }
    return ([double]$sorted[$mid - 1] + [double]$sorted[$mid]) / 2.0
}

function Read-Result([string]$path) {
    if (-not (Test-Path $path)) { return $null }
    $line = (Get-Content $path -Raw).Trim()
    if (-not $line) { return $null }
    $parts = $line -split '\s+'
    if ($parts.Count -lt 2) { return $null }
    $ms = 0.0; $bytes = 0.0
    if (-not [double]::TryParse($parts[0], [ref]$ms)) { return $null }
    if (-not [double]::TryParse($parts[1], [ref]$bytes)) { return $null }
    if ($bytes -le 0) { return $null }
    return @{ Ms = $ms; Bytes = $bytes }
}

# ---------------- run loop ----------------
$results = @()
$watchAll = [Diagnostics.Stopwatch]::StartNew()

foreach ($scenario in $wanted) {
    for ($i = 1; $i -le $Runs; $i++) {
        $resultFile = Join-Path $workDir "result-$scenario-$i.txt"
        Remove-Result $resultFile

        # cmd.exe: run the emitter, then keep the pane alive for the drain measurement.
        $runCmd = Join-Path $workDir "run-$scenario-$i.cmd"
        @(
            "`"${runner}`" $MB `"$resultFile`" $scenario $Cols $Rows",
            'timeout /t 300 >nul'
        ) | Set-Content -Path $runCmd -Encoding ascii

        $before = @($Win::Visible())
        # Single argument string, like perf-terminals.ps1's Get-Launch: an array here makes
        # PowerShell re-quote the pieces and Gui's -e command loses its quotes.
        $launchArgs = "--config-file=`"$cfg`" --window-width=$Cols --window-height=$Rows " +
                      "-e `"cmd /c $runCmd`""
        $proc = Start-Process -FilePath $GuiExe -ArgumentList $launchArgs -PassThru
        $window = Wait-Window -before $before -timeoutSeconds $MaxSecs
        if (-not $window) {
            Write-Warning "$scenario run $i : no window appeared"
            if (-not $protected.ContainsKey($proc.Id)) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
            continue
        }

        $Win::ShowWindow($window.Handle, 3) | Out-Null   # SW_MAXIMIZE
        $Win::SetForegroundWindow($window.Handle) | Out-Null
        Start-Sleep -Milliseconds 300
        $term = Get-Process -Id $window.Pid -ErrorAction SilentlyContinue
        if (-not $term) { Write-Warning "$scenario run $i : terminal process gone"; continue }

        $cpu0 = $term.TotalProcessorTime
        $peakBytes = 0L

        # Poll for the result, sampling peak memory.
        $flood = $null
        $poll = [Diagnostics.Stopwatch]::StartNew()
        while ($poll.Elapsed.TotalSeconds -lt $MaxSecs) {
            Start-Sleep -Milliseconds 50
            $flood = Read-Result $resultFile
            $term.Refresh()
            if ($term.HasExited) { break }
            if ($term.PrivateMemorySize64 -gt $peakBytes) { $peakBytes = $term.PrivateMemorySize64 }
            if ($flood) { break }
        }
        if (-not $flood) {
            Write-Warning "$scenario run $i : no flood result (timeout or crash)"
            Close-Gui $window.Handle $window.Pid
            continue
        }

        # The emitter returns once the pipe took the last byte; wait for the pane to drain
        # and paint (CPU flat for three samples), like perf-terminals.ps1.
        $flat = 0
        $last = $term.TotalProcessorTime
        $settle = [Diagnostics.Stopwatch]::StartNew()
        while ($settle.Elapsed.TotalSeconds -lt 20 -and $flat -lt 3) {
            Start-Sleep -Milliseconds 250
            $term.Refresh()
            if ($term.HasExited) { break }
            $now = $term.TotalProcessorTime
            if (($now - $last).TotalMilliseconds -lt 20) { $flat++ } else { $flat = 0 }
            $last = $now
            if ($term.PrivateMemorySize64 -gt $peakBytes) { $peakBytes = $term.PrivateMemorySize64 }
        }

        $seconds = $flood.Ms / 1000.0
        $row = [pscustomobject]@{
            scenario  = [string]$scenario
            run       = $i
            mbps      = [math]::Round(($flood.Bytes / 1MB) / $seconds, 1)
            cpuS      = [math]::Round(($last - $cpu0).TotalSeconds, 2)
            drainS    = [math]::Round($settle.Elapsed.TotalSeconds, 2)
            endToEnd  = [math]::Round($seconds + $settle.Elapsed.TotalSeconds, 2)
            peakMB    = [math]::Round($peakBytes / 1MB, 1)
        }
        $results += $row
        Write-Host ("{0,-20} {1}: {2,8} MB/s  drain {3,5}s  endToEnd {4,5}s" -f `
            $row.scenario, $row.run, $row.mbps, $row.drainS, $row.endToEnd)

        Close-Gui $window.Handle $window.Pid
        Remove-Result $resultFile
    }
}

# ---------------- report ----------------
if ($results.Count -eq 0) { Write-Warning 'no results collected'; exit 1 }

Write-Step 'Summary (median per scenario)'
$headers = @('scenario', 'mbps', 'drainS', 'endToEnd', 'peakMB')
$summary = $results | Group-Object scenario | ForEach-Object {
    $g = $_.Group
    [pscustomobject]@{
        scenario = $_.Name
        mbps     = [math]::Round((Get-Median $g.mbps), 1)
        drainS   = [math]::Round((Get-Median $g.drainS), 2)
        endToEnd = [math]::Round((Get-Median $g.endToEnd), 2)
        peakMB   = [math]::Round((Get-Median $g.peakMB), 1)
    }
}
$summary | Format-Table -AutoSize | Out-Host

if ($Dat) {
    # vtebench-style .dat: one block per scenario, columns = run + end-to-end seconds.
    $lines = @()
    foreach ($name in ($summary.scenario)) {
        $lines += "# $name"
        $run = 0
        foreach ($r in ($results | Where-Object { $_.scenario -eq $name })) {
            $run++
            $lines += "$run $($r.endToEnd)"
        }
        $lines += ''
    }
    Set-Content -Path $Dat -Value $lines -Encoding ascii
    Write-Detail "dat written: $Dat"
}

Write-Detail "elapsed $([math]::Round($watchAll.Elapsed.TotalSeconds, 1)) s"
