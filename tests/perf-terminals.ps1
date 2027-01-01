<#
.SYNOPSIS
    Compares Gui's start-up, idle cost, flood throughput and the cost of a full layout with
    terminals installed on the same machine (Windows Terminal through wt.exe, WezTerm through
    wezterm.exe, otty through otty.exe, Rex through Rex.exe, Kero through Kero.exe).

.DESCRIPTION
    Every terminal is driven the way a user drives it: an empty window with a prompt, then a
    fixed amount of output written by tests/perf-emitter through the pane. Each mode reports
    its own numbers:

    startup  process start -> a visible window of the terminal's own process, then idle CPU
             and private bytes over -IdleSeconds with a prompt on screen.
    emit     a 64 MiB (or -MB) flood through the pane: the emitter's own wall time (the
             pseudoconsole only accepts bytes as fast as the terminal drains them), the
             terminal's CPU while it absorbs and paints, the time until its CPU goes flat
             again, and the peak private bytes during the flood.

    tabs     ten (or -Tabs) tabs in one window, each with its own shell: private bytes with
             the layout settled, the idle CPU the extra panes cost, and the difference to the
             empty window divided by the tabs added.
    split    the same, for one tab split into -Splits + 1 panes.

    Comparisons happen in a maximized window, because the paint cost scales with the grid:
    Gui starts with "maximize = true" in the one-key config it is launched with, Windows
    Terminal with -M, and a window that does not arrive maximized is maximized with
    ShowWindow right after it appears, before anything is measured. otty restores its own
    window state; a window that is already fullscreen covers the work area too and is
    accepted as-is. The window rect is checked against the monitor's work area, so a window
    that stayed windowed is reported instead of silently measured.

    Every window in the tabs and split passes starts with -Command (default "cmd /k") and
    every tab or pane they add runs the same thing, so the layout numbers are not mixed with
    a second shell: Windows Terminal, WezTerm (through a launch config that only overrides
    default_prog), otty, Rex and Kero (through their control CLIs) are told the shell on the
    command line of each new tab or pane, Gui through a one-key config file it is launched
    with (its chords only run the configured command). -DefaultShell therefore covers startup
    and emit only. otty reopens its saved session, so its first panes keep that session's
    shell; they are part of the baseline, and its saved session is put back the way it was.
    In emit, the flood is pasted into that restored pane as an unquoted .cmd path.
    Rex opens a fresh session per run, whose first block runs Rex's configured shell -- only
    the tabs and panes added on top run -Command -- and the session is killed again when the
    run ends. Kero opens a fresh session per run whose first pane runs -Command as well, and
    closes every session the run opened when it ends.

    The tabs and split passes build the layout the way a user does: Gui and WezTerm through
    their own chords (Ctrl+Shift+T for a tab; Gui: Ctrl+Shift+O, WezTerm: Ctrl+Shift+Alt+"
    for a split), Windows Terminal through its command line, otty, Rex and Kero through
    their control CLIs (otty tab new / otty pane split, rex window new / rex split, kero new
    / kero split). Every new tab or pane starts a shell, so the shell count read out of the
    process tree says whether the layout is complete -- a dropped chord or a refused IPC call
    shows up there instead of hiding in a smaller footprint. Rex and Kero keep their shells
    in daemons (rex-server, kerod), so their layouts are counted through "rex block ls" /
    "kero ls" instead. baseMb is the same window measured before the layout and
    shells/baseShells is the count it had, so terminals with different base footprints (otty
    reopens its saved session) stay comparable, and addedMb is that difference per extra tab
    or pane. tests/perf-gui.ps1 measures the same two layouts for Gui alone, against a saved
    baseline and with pass/fail limits.

    Read the emit numbers with the buffering difference in mind: Gui's reader thread takes the
    pipe and queues the backlog for the UI thread, so its MB/s is pipe acceptance and the queue
    shows up as a private-byte spike. Windows Terminal parses on its UI thread, so its MB/s is
    real processing speed and its memory stays flat. The end-to-end column (emit + drain) is
    the one that compares. Rex and Kero are measured through their client process only: the
    VT parsing happens in their daemons (rex-server, kerod; the user's own instance keeps
    running), so their CPU column is the client's rendering cost and the daemon's parse cost
    is not counted. Only the sessions a run opened are closed afterwards (Rex's
    window/session/recents state files are put back the way they were, and Kero's sessions
    live in a fixed "gui-perf" project so a run adds no per-directory sidebar entry). Kero's
    app is single-instance: when the user's app is running, `kero` hands the launch to it and
    the new window belongs to that existing process. The window is new, so it is measured;
    that process is never killed, and if the user already had other Kero windows the run
    warns that their cost is included in the process-wide CPU and memory.

    Windows are measured in the foreground: a background window is composited, and in a
    terminal that parses on the UI thread also processed, at a throttled rate.

.EXAMPLE
    ./tests/perf-terminals.ps1 -Mode startup -Runs 3
    ./tests/perf-terminals.ps1 -Mode emit -MB 64 -Runs 3
    ./tests/perf-terminals.ps1 -Mode tabs -Tabs 10 -Runs 3
    ./tests/perf-terminals.ps1 -Mode split -Splits 4 -Runs 3
    ./tests/perf-terminals.ps1 -Mode startup -Terminal gui,wt,wez,rex -DefaultShell
#>
[CmdletBinding()]
param(
    [ValidateSet('gui', 'wt', 'wez', 'otty', 'rex', 'kero')][string[]]$Terminal = @('gui', 'wt', 'wez', 'otty', 'rex', 'kero'),
    [ValidateSet('startup', 'emit', 'tabs', 'split')][string]$Mode = 'startup',
    [int]$Runs = 3,
    [int]$MB = 64,
    [int]$Tabs = 10,
    [int]$Splits = 4,
    [string]$Command = 'cmd /k',
    [int]$IdleSeconds = 10,
    [switch]$DefaultShell,
    # Kept for existing command lines: emit now pastes into the restored otty pane by default.
    [switch]$OttyPaste,
    [string]$GuiExe = '',
    [string]$WtExe = '',
    [string]$WezExe = '',
    [string]$OttyExe = '',
    [string]$RexExe = '',
    [string]$KeroExe = ''
)

$ErrorActionPreference = 'Stop'

if ($DefaultShell -and $Mode -in @('tabs', 'split')) {
    Write-Warning "-DefaultShell covers startup and emit only; the $Mode pass runs -Command ($Command)"
}

# Add-Type compiles into the current AppDomain, which outlives the script when it is run
# twice in the same shell. Give the helper a versioned name and reuse it when present so a
# second run does not fail with "type Win already exists", nor pick up an older definition.
$Win = 'WinPerf3' -as [type]
if (-not $Win) {
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class WinPerf3 {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr h, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO mi);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool attach);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] public struct MONITORINFO { public int Size; public RECT Monitor; public RECT Work; public uint Flags; }
    // A window counts as maximized for the benchmark when its rect covers its monitor's work
    // area (the taskbar stays, which is what "fullscreen" means here). A terminal that
    // restored true fullscreen covers the work area too and is accepted; only a windowed run
    // fails this, and that is reported instead of measured.
    public static bool Maximized(IntPtr h) {
        RECT r; if (!GetWindowRect(h, out r)) return false;
        var mi = new MONITORINFO(); mi.Size = Marshal.SizeOf(mi);
        if (!GetMonitorInfo(MonitorFromWindow(h, 2), ref mi)) return false;
        return r.L <= mi.Work.L + 2 && r.T <= mi.Work.T + 2 && r.R >= mi.Work.R - 2 && r.B >= mi.Work.B - 2;
    }
    public static List<IntPtr> Visible() {
        var list = new List<IntPtr>();
        EnumWindows((h, l) => {
            if (!IsWindowVisible(h)) return true;
            RECT r; if (!GetWindowRect(h, out r)) return true;
            if (r.R - r.L < 300 || r.B - r.T < 200) return true;
            if (GetWindowTextLength(h) == 0) return true;
            list.Add(h);
            return true;
        }, IntPtr.Zero);
        return list;
    }
    public static uint Pid(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
    public static string Title(IntPtr h) { var sb = new StringBuilder(512); GetWindowText(h, sb, 512); return sb.ToString(); }
    // SW_RESTORE (9) also unmaximizes a maximized window. Focus is used on an already
    // maximized window before layout chords and pastes, so restore only a minimized one.
    public static void Focus(IntPtr h) {
        if (IsIconic(h)) ShowWindow(h, 9);
        IntPtr fg = GetForegroundWindow();
        uint fgThread = GetWindowThreadProcessId(fg, IntPtr.Zero);
        uint mine = GetCurrentThreadId();
        AttachThreadInput(mine, fgThread, true);
        SetForegroundWindow(h);
        AttachThreadInput(mine, fgThread, false);
        SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, 0x0003);
    }
    public static void PasteShift() {
        keybd_event(0x11, 0x1D, 0, UIntPtr.Zero);
        keybd_event(0x10, 0x2A, 0, UIntPtr.Zero);
        keybd_event(0x56, 0x2F, 0, UIntPtr.Zero);
        keybd_event(0x56, 0x2F, 2, UIntPtr.Zero);
        keybd_event(0x10, 0x2A, 2, UIntPtr.Zero);
        keybd_event(0x11, 0x1D, 2, UIntPtr.Zero);
    }
    public static void PasteCtrl() {
        keybd_event(0x11, 0x1D, 0, UIntPtr.Zero);
        keybd_event(0x56, 0x2F, 0, UIntPtr.Zero);
        keybd_event(0x56, 0x2F, 2, UIntPtr.Zero);
        keybd_event(0x11, 0x1D, 2, UIntPtr.Zero);
    }
    public static void PasteCtrlShift() {
        keybd_event(0x11, 0x1D, 0, UIntPtr.Zero);
        keybd_event(0x10, 0x2A, 0, UIntPtr.Zero);
        keybd_event(0x56, 0x2F, 0, UIntPtr.Zero);
        keybd_event(0x56, 0x2F, 2, UIntPtr.Zero);
        keybd_event(0x10, 0x2A, 2, UIntPtr.Zero);
        keybd_event(0x11, 0x1D, 2, UIntPtr.Zero);
    }
    public static void Enter() {
        keybd_event(0x0D, 0x1C, 0, UIntPtr.Zero);
        keybd_event(0x0D, 0x1C, 2, UIntPtr.Zero);
    }
    // "vk, scancode" pairs, pressed in order and released in reverse so the modifiers are
    // still down when the terminal sees the key.
    public static void Combo(byte[] keys) {
        for (int i = 0; i < keys.Length; i += 2) keybd_event(keys[i], keys[i + 1], 0, UIntPtr.Zero);
        for (int i = keys.Length - 2; i >= 0; i -= 2) keybd_event(keys[i], keys[i + 1], 2, UIntPtr.Zero);
    }
}
"@
    $Win = 'WinPerf3' -as [type]
}

# ---------------- paths ----------------

$repoRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($GuiExe)) {
    $GuiExe = Join-Path $repoRoot 'windows/Gui/bin/x64/Release/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if ([string]::IsNullOrEmpty($WtExe)) {
    $WtExe = (Get-Command wt.exe -ErrorAction SilentlyContinue).Source
}
if ([string]::IsNullOrEmpty($WezExe)) {
    $WezExe = (Get-Command wezterm.exe -ErrorAction SilentlyContinue).Source
}
if ([string]::IsNullOrEmpty($OttyExe)) {
    $OttyExe = (Get-Command otty.exe -ErrorAction SilentlyContinue).Source
}
if ([string]::IsNullOrEmpty($RexExe)) {
    # Rex installs no PATH entry or registry key here; the tray client that is already
    # running is the most reliable place to find the exe when -RexExe is not given.
    $RexExe = (Get-Command Rex.exe -ErrorAction SilentlyContinue).Source
    if ([string]::IsNullOrEmpty($RexExe)) {
        $RexExe = Get-Process Rex -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty Path
    }
}
if ([string]::IsNullOrEmpty($KeroExe)) {
    # Same shape as Rex: the exe is not on PATH here, and the client or kerod that is
    # already running carries the path.
    $KeroExe = (Get-Command kero.exe -ErrorAction SilentlyContinue).Source
    if ([string]::IsNullOrEmpty($KeroExe)) {
        $KeroExe = Get-Process Kero -ErrorAction SilentlyContinue |
            Where-Object { $_.Path } | Select-Object -First 1 -ExpandProperty Path
    }
}

$exeFor = @{ gui = $GuiExe; wt = $WtExe; wez = $WezExe; otty = $OttyExe; rex = $RexExe; kero = $KeroExe }
$processFor = @{ gui = 'Gui'; wt = 'WindowsTerminal'; wez = 'wezterm-gui'; otty = 'otty'; rex = 'Rex'; kero = 'Kero' }

foreach ($app in $Terminal) {
    if (-not $exeFor[$app] -or -not (Test-Path $exeFor[$app])) {
        Write-Warning "$app : executable not found ($($exeFor[$app])); skipped"
    }
}
$Terminal = @($Terminal | Where-Object { $exeFor[$_] -and (Test-Path $exeFor[$_]) })
if ($Terminal.Count -eq 0) { throw 'no terminal to measure' }

# Rex is driven through the CLI its client ships (rex-server.exe, printed by --server-path):
# sessions, windows, blocks and sent input all go through the running rex-server. Kero's CLI
# is the client executable itself (argv picks app, kerod or command), so no second path.
$RexCli = ''
if ($Terminal -contains 'rex') {
    $RexCli = (& $RexExe --server-path 2>&1 | Out-String).Trim()
    if (-not (Test-Path $RexCli)) {
        Write-Warning "rex : server CLI not found ($RexCli); skipped"
        $Terminal = @($Terminal | Where-Object { $_ -ne 'rex' })
        if ($Terminal.Count -eq 0) { throw 'no terminal to measure' }
    }
}

# Kero keeps sessions in its kerod daemon, the way Rex keeps them in rex-server; a run that
# had to start the daemon stops it again, one that found it running leaves it alone.
$kerodWasRunning = $false
if ($Terminal -contains 'kero') {
    $kerodWasRunning = [bool](Get-CimInstance Win32_Process -Filter "Name='Kero.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match '__kerod' } | Select-Object -First 1)
}

$emitterProject = Join-Path $PSScriptRoot 'perf-emitter'
$emitterExe = Join-Path $emitterProject 'bin/Release/net10.0/emit.exe'
if (-not (Test-Path $emitterExe)) {
    Write-Host 'building tests/perf-emitter...'
    & dotnet build $emitterProject -c Release -v q --nologo
    if ($LASTEXITCODE -ne 0) { throw "emitter build failed ($LASTEXITCODE)" }
}

$workDir = Join-Path $env:TEMP 'gui-perf-emitter'
New-Item -ItemType Directory -Path $workDir -Force | Out-Null

# Run a copy from %TEMP%: every terminal is handed the same short, space-free path, and otty's
# git-bash pane gets a C: path even when the repository lives on another drive.
$runner = Join-Path $workDir 'emit.exe'
Copy-Item (Join-Path (Split-Path -Parent $emitterExe) '*') $workDir -Force

# The terminal copies that live outside this repo put their state in the user's profile; a
# benchmark run must hand those files back untouched (Rex records the last session, recent
# folders and window geometry of every window it opens).
$rexStateDir = Join-Path $env:LOCALAPPDATA 'Superlogical\Rex'
$rexState = @{}
if ($Terminal -contains 'rex') {
    foreach ($name in 'last_sessions.json', 'recents.json', 'window.json') {
        $path = Join-Path $rexStateDir $name
        if (Test-Path $path) { $rexState[$name] = [IO.File]::ReadAllBytes($path) }
    }
}
# A run that had to start rex-server (no tray or service was running) stops it again; a
# server that was already there belongs to the user and is left alone.
$rexServerWasRunning = $false
if ($Terminal -contains 'rex') {
    & $RexCli server status --autostart=false *> $null
    $rexServerWasRunning = $LASTEXITCODE -eq 0
}

# Gui takes a pane's shell from the "command" config key, not from a launch flag ("-e" only
# covers the first tab); "profile = none" clears the profiles so the chord's new tab falls back
# to that key instead of "new-tab-profile" (Windows PowerShell by default), and the window and
# every tab opened in it then run the same -Command. The file is read after the default config,
# so it wins over a "command" the user set there. "maximize = true" opens the window maximized,
# which is where every pass is measured; the startup and emit launches get a config file with
# just that key.
$guiLayoutConfig = Join-Path $workDir 'gui-layout-config'
Set-Content -Path $guiLayoutConfig -Value @('command = ' + $Command, 'profile = none', 'maximize = true') -Encoding utf8
$guiMaximizeConfig = Join-Path $workDir 'gui-maximize-config'
Set-Content -Path $guiMaximizeConfig -Value 'maximize = true' -Encoding utf8

# WezTerm's new tabs and splits follow default_prog, which the user's own config sets to
# pwsh. The layout passes need the same -Command everywhere, so they are launched with a
# wrapper config that runs the user's config and overrides only default_prog; the window is
# still the user's wezterm, with only that one value replaced. The first pane takes the
# command on the launch line and does not depend on the wrapper.
function ConvertTo-LuaString([string]$value) {
    return "'" + ($value -replace '\\', '\\\\' -replace "'", "\'") + "'"
}
$wezLayoutConfig = Join-Path $workDir 'wez-layout-config.lua'
$wezUserConfig = @(
    $env:WEZTERM_CONFIG_FILE,
    $(if ($env:XDG_CONFIG_HOME) { Join-Path $env:XDG_CONFIG_HOME 'wezterm/wezterm.lua' }),
    (Join-Path $env:USERPROFILE '.config/wezterm/wezterm.lua'),
    (Join-Path $env:USERPROFILE '.wezterm.lua')
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$wezProg = ($Command -split '\s+') | ForEach-Object { ConvertTo-LuaString $_ }
$wezDefaultProg = 'config.default_prog = { ' + ($wezProg -join ', ') + ' }'
if ($wezUserConfig) {
    $wezLua = @(
        ('local ok, config = pcall(dofile, [[{0}]])' -f $wezUserConfig),
        'if not ok or type(config) ~= ''table'' then config = {} end',
        $wezDefaultProg,
        'return config'
    )
}
else {
    $wezLua = @('local config = {}', $wezDefaultProg, 'return config')
}
# No BOM: the Lua loader reads this file as the config, and a BOM would break the first line.
[IO.File]::WriteAllText($wezLayoutConfig, ($wezLua -join "`n") + "`n")

# Process ids that existed before the run: never kill them. Windows that were already on
# screen are filtered out by $before / Wait-Window; a new window can still belong to one of
# these processes (Kero is single-instance), which the run loop handles separately.
$protected = @{}
foreach ($name in 'Gui', 'WindowsTerminal', 'wezterm-gui', 'wezterm', 'wezterm-mux-server',
    'otty', 'Rex', 'rex-server', 'Kero') {
    Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object { $protected[$_.Id] = $true }
}

# ---------------- helpers ----------------

function Wait-Window($before, [string]$processName, [int]$timeoutSeconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $timeoutSeconds) {
        foreach ($h in $Win::Visible()) {
            if ($before -contains $h) { continue }
            $owner = Get-Process -Id ([int]$Win::Pid($h)) -ErrorAction SilentlyContinue
            if (-not $owner -or $owner.ProcessName -ne $processName) { continue }
            $seen = [math]::Round($watch.Elapsed.TotalSeconds, 2)
            Start-Sleep -Milliseconds 400
            if (-not $Win::IsWindow($h)) { continue }
            $owner.Refresh()
            if ($owner.HasExited) { continue }
            return @{ Handle = $h; Pid = [int]$owner.Id; Seconds = $seen; Title = $Win::Title($h) }
        }
        Start-Sleep -Milliseconds 20
    }
    return $null
}

# Windows of a process that were already on screen before this launch. A new Kero window can
# belong to the user's running app, so these say whether its process-wide CPU and memory are
# this run's alone or include the user's other windows.
function Get-OldWindowsOf([int]$owner, $before) {
    $count = 0
    foreach ($h in $Win::Visible()) {
        if ($before -notcontains $h) { continue }
        if ([int]$Win::Pid($h) -eq $owner) { $count++ }
    }
    return $count
}

function Close-Terminal([IntPtr]$handle, [int]$owner, $launcher) {
    $Win::PostMessage($handle, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
    Start-Sleep -Milliseconds 1500
    if (-not $protected.ContainsKey($owner)) {
        $p = Get-Process -Id $owner -ErrorAction SilentlyContinue
        if ($p) { Stop-Process -Id $owner -Force -ErrorAction SilentlyContinue }
    }
    # WezTerm's "wezterm.exe start" stays alive as the GUI's parent and exits with its window;
    # a stuck one would look like someone else's wezterm to the next run.
    if ($launcher -and -not $protected.ContainsKey($launcher.Id)) {
        $launcher.Refresh()
        if (-not $launcher.HasExited) { Stop-Process -Id $launcher.Id -Force -ErrorAction SilentlyContinue }
    }
}

# Every pass measures a maximized window. Gui opens that way ("maximize = true" in the
# one-key launch config) and Windows Terminal through -M; any window that did not (a restored
# session state, an app ignoring its own settings) is maximized with ShowWindow, the same
# thing the maximize button does. A terminal that restored true fullscreen (otty keeps its own
# window state) covers the work area too and is left alone. The rect is checked against the
# monitor's work area, so a window that stayed windowed is reported instead of measured.
function Enter-Maximized([string]$app, [IntPtr]$window) {
    if ($Win::Maximized($window)) { return $true }
    $Win::Focus($window)
    Start-Sleep -Milliseconds 300
    $Win::ShowWindow($window, 3) | Out-Null
    Start-Sleep -Milliseconds 800
    if ($Win::Maximized($window)) { return $true }
    Write-Warning ("{0}: window did not maximize" -f $app)
    return $false
}

# Chords, in "vk, scancode" pairs. Gui and WezTerm are driven through their own default keys
# for the layout passes; Windows Terminal, otty and Rex take the shell on a command line
# instead, so their tabs cannot end up on a default profile.
$Chords = @{
    gui  = @{
        tabs  = [byte[]](0x11, 0x1D, 0x10, 0x2A, 0x54, 0x14)             # ctrl+shift+t
        split = [byte[]](0x11, 0x1D, 0x10, 0x2A, 0x4F, 0x18)             # ctrl+shift+o
    }
    wez  = @{
        tabs  = [byte[]](0x11, 0x1D, 0x10, 0x2A, 0x54, 0x14)             # ctrl+shift+t
        split = [byte[]](0x11, 0x1D, 0x10, 0x2A, 0x12, 0x38, 0xDE, 0x28) # ctrl+shift+alt+"
    }
}

# Waits until the process has been quiet for two consecutive samples, so start-up work and
# the paint that follows a chord are never mistaken for idle cost.
function Wait-Quiet([Diagnostics.Process]$process, [double]$quotaSeconds = 0.005,
    [int]$quietTicks = 2, [double]$capSeconds = 20) {
    $settle = [Diagnostics.Stopwatch]::StartNew()
    $quiet = 0
    $process.Refresh()
    $previous = $process.TotalProcessorTime
    while ($settle.Elapsed.TotalSeconds -lt $capSeconds -and $quiet -lt $quietTicks) {
        Start-Sleep -Milliseconds 500
        $process.Refresh()
        if ($process.HasExited) { return }
        $used = ($process.TotalProcessorTime - $previous).TotalSeconds
        $previous = $process.TotalProcessorTime
        if ($used -lt $quotaSeconds) { $quiet++ } else { $quiet = 0 }
    }
}

function Set-Layout([string]$app, [string]$mode, [IntPtr]$window, [int]$count, [string]$session) {
    if ($count -le 0) { return }
    $Win::Focus($window)
    Start-Sleep -Milliseconds 500

    # otty builds the layout over its control socket and takes the shell as one executable
    # (not a command line), so only the first word of -Command is passed. Each new tab or pane
    # takes the focus, which is what nests the splits.
    if ($app -eq 'otty') {
        $exe = ($Command -split '\s+')[0]
        for ($i = 0; $i -lt $count; $i++) {
            if ($mode -eq 'tabs') {
                & $OttyExe tab new --command $exe | Out-Null
            }
            else {
                & $OttyExe pane split --direction right --command $exe | Out-Null
            }
            Start-Sleep -Milliseconds 400
        }
        return
    }

    # Rex builds the layout in the session its client opened: rex window new adds a tab,
    # rex split a pane next to the focused block (which the new block takes over, so the
    # splits nest). Both take the command line to run.
    if ($app -eq 'rex') {
        $words = $Command -split '\s+'
        for ($i = 0; $i -lt $count; $i++) {
            if ($mode -eq 'tabs') {
                & $RexCli @(@('window', 'new', '-s', $session, '--') + $words) | Out-Null
            }
            else {
                & $RexCli @(@('split', '-s', $session, '--') + $words) | Out-Null
            }
            Start-Sleep -Milliseconds 900
        }
        return
    }

    # Kero builds the layout out of sessions (its tabs) and panes: kero new adds a session,
    # kero split a pane beside the focused one (whose id it prints and which the new pane
    # takes over, so the splits nest). Both take the command line to run.
    if ($app -eq 'kero') {
        $words = $Command -split '\s+'
        $target = $session
        for ($i = 0; $i -lt $count; $i++) {
            if ($mode -eq 'tabs') {
                $null = Start-KeroSession $words
            }
            else {
                $new = (& $KeroExe @(@('split', $target, '-d', $workDir, '--') + $words) 2>&1 | Out-String).Trim()
                if ($new) { $target = $new }
            }
            Start-Sleep -Milliseconds 900
        }
        return
    }

    # Windows Terminal's new tab would follow its default profile, so the tab (or split) is
    # asked for on the command line with the shell named: "-w 0" is the window just measured.
    if ($app -eq 'wt') {
        $wtArgs = @('-w', '0')
        if ($mode -eq 'tabs') { $wtArgs += 'new-tab' } else { $wtArgs += @('split-pane', '-V') }
        $wtArgs += ($Command -split '\s+')
        for ($i = 0; $i -lt $count; $i++) {
            & $WtExe @wtArgs | Out-Null
            # The new tab or pane has to exist and be focused before the next split.
            Start-Sleep -Milliseconds 900
        }
        return
    }

    # Gui's and WezTerm's chords open the tab or split on the "command" / default_prog their
    # launch config carries, so there is nothing extra to pass here.
    $keys = $Chords[$app][$mode]
    for ($i = 0; $i -lt $count; $i++) {
        $Win::Combo($keys)
        # The chord has to be handled, and the new tab or pane focused, before the next one;
        # a chord that arrives during the previous one's layout is dropped.
        Start-Sleep -Milliseconds 700
    }
}

# otty's ids for its tabs or panes ("tabs"/"panes"), read over the control socket. An empty
# list means the query failed, which the cleanup treats as "do not touch anything".
function Get-OttyIds([string]$kind) {
    try {
        $json = & $OttyExe $kind list --json 2>&1 | Out-String
        return @((ConvertFrom-Json $json).data | ForEach-Object { $_.id })
    }
    catch {
        return @()
    }
}

# otty reopens its saved session when it starts and writes the layout back when it closes, so
# a measured window would become the session the user reopens next time. The tabs or panes
# this pass added are closed again before the window goes away.
function Clear-OttyLayout([string]$mode, [string[]]$tabIds, [string[]]$paneIds) {
    if ($mode -eq 'tabs') {
        if ($tabIds.Count -eq 0) { return }
        foreach ($id in Get-OttyIds 'tab') {
            if ($tabIds -notcontains $id) { & $OttyExe tab close -y $id | Out-Null }
        }
    }
    else {
        if ($paneIds.Count -eq 0) { return }
        foreach ($id in Get-OttyIds 'pane') {
            if ($paneIds -notcontains $id) { & $OttyExe pane close -y $id | Out-Null }
        }
    }
    Start-Sleep -Milliseconds 500
}

# otty can show a scratch window first and then restore the saved session's window, which is
# the one that ends up in front and the one a user types into. Both belong to the same
# process; after a short settle the process's foreground window replaces the handle found at
# start-up (the time-to-window number stays the first window's).
function Find-OttyWindow([int]$owner, [IntPtr]$current) {
    Start-Sleep -Milliseconds 2500
    $fg = $Win::GetForegroundWindow()
    if ($fg -ne [IntPtr]::Zero -and [int]$Win::Pid($fg) -eq $owner) { return $fg }
    if ($current -ne [IntPtr]::Zero -and $Win::IsWindow($current)) { return $current }
    foreach ($h in $Win::Visible()) {
        if ([int]$Win::Pid($h) -eq $owner) { return $h }
    }
    return $current
}

# Rex's sessions, as seen by the server. Every measured client opens its own session; the
# ids before the launch are the baseline that tells the new one apart.
function Get-RexSessions {
    try {
        $json = & $RexCli ls --json 2>&1 | Out-String
        return @((ConvertFrom-Json $json).sessions | ForEach-Object { $_.session_id })
    }
    catch {
        return @()
    }
}

function Get-RexSession([string[]]$before) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt 15) {
        $new = @(Get-RexSessions | Where-Object { $before -notcontains $_ })
        if ($new.Count -gt 0) { return $new[0] }
        Start-Sleep -Milliseconds 300
    }
    return $null
}

# Rex keeps its shells in the shared rex-server, not under the client process, so the layout
# is checked through the session's blocks instead of the process tree.
function Measure-RexBlocks([string]$session) {
    if (-not $session) { return 0 }
    try {
        $json = & $RexCli block ls -s $session --json 2>&1 | Out-String
        return @((ConvertFrom-Json $json).blocks).Count
    }
    catch {
        return 0
    }
}

function Stop-RexSession([string]$session) {
    if (-not $session) { return }
    & $RexCli kill $session | Out-Null
    Start-Sleep -Milliseconds 600
}

# Kero keeps sessions in its kerod daemon: the measured client renders the focused session,
# and the passes create and close sessions of their own through the client CLI ("kero ls
# --json", "kero new", "kero split", "kero send", "kero close"). ConvertFrom-Json hands a
# top-level array back as one object under Windows PowerShell, so the sessions are written to
# the pipeline one by one and every caller sees a normal list.
function Get-KeroSessions {
    try {
        $json = & $KeroExe ls --json 2>&1 | Out-String
        $list = ConvertFrom-Json $json
        foreach ($session in $list) { $session }
    }
    catch {
    }
}

# The panes of the sessions this run created -- the ones that were not there before it.
function Measure-KeroPanes([string[]]$before) {
    $count = 0
    foreach ($session in Get-KeroSessions) {
        if ($before -notcontains $session.id) { $count += @($session.panes).Count }
    }
    return $count
}

# A session of our own, shown in the measured window: sessions are Kero's tabs, and the
# benchmark never types into the user's. "gui-perf" is a fixed project so runs do not add a
# sidebar entry per starting directory. --json is parsed rather than taking the first line:
# a CLI error (a stale kerod that cannot load ghostty-vt.dll, for instance) is otherwise
# returned as if it were a session id and the run reports phantom shells and negative memory.
function Start-KeroSession([string[]]$words) {
    $argv = @('new', '-f', '-p', 'gui-perf', '-d', $workDir, '--json')
    if ($words) { $argv += @('--') + $words }
    $output = (& $KeroExe @argv 2>&1 | Out-String)
    try {
        $created = $output | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        return $null
    }
    $id = $created.id
    if (-not $id) { return $null }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt 10) {
        $session = Get-KeroSessions | Where-Object { $_.id -eq $id }
        if ($session -and @($session.panes).Count -gt 0) { return $id }
        Start-Sleep -Milliseconds 200
    }
    # Keep the id even when the pane never came up: cleanup closes the session it created.
    return $id
}

function Close-KeroSessions([string[]]$before) {
    foreach ($session in Get-KeroSessions) {
        if ($before -notcontains $session.id) { & $KeroExe close $session.id | Out-Null }
    }
    Start-Sleep -Milliseconds 500
}

# Both daemon-backed terminals end a run by closing what it opened: Rex keeps the layout
# inside one session, so killing that session is enough; Kero's tabs are sessions of their
# own, so every session that was not there before the launch is closed.
function Clear-Sessions([string]$app, [string]$rexSession, [string[]]$keroBefore) {
    if ($app -eq 'rex') { Stop-RexSession $rexSession }
    elseif ($app -eq 'kero') { Close-KeroSessions $keroBefore }
}

# Shells under the terminal, found by walking the process tree: a shell is never a direct
# child (the pseudoconsole host sits in between), so every descendant whose name is a shell
# counts. This is how the table can tell a chord that opened its pane from one that was lost.
function Measure-Shells([int]$rootPid) {
    try {
        $processes = Get-CimInstance Win32_Process -ErrorAction Stop |
            Select-Object ProcessId, ParentProcessId, Name
    }
    catch {
        return 0
    }

    $children = @{}
    foreach ($p in $processes) {
        $parent = [int]$p.ParentProcessId
        if (-not $children.ContainsKey($parent)) { $children[$parent] = New-Object System.Collections.ArrayList }
        [void]$children[$parent].Add($p)
    }

    $count = 0
    $pending = New-Object System.Collections.Stack
    $pending.Push($rootPid)
    while ($pending.Count -gt 0) {
        $owner = [int]$pending.Pop()
        if (-not $children.ContainsKey($owner)) { continue }
        foreach ($child in $children[$owner]) {
            if ($child.Name -match '^(pwsh|powershell|cmd|bash|wsl|nu)\.exe$') { $count++ }
            $pending.Push([int]$child.ProcessId)
        }
    }
    return $count
}

function New-Flood([string]$app, [int]$run) {
    $result = Join-Path $workDir ("result-{0}-{1}.txt" -f $app, $run)
    $cmd = Join-Path $workDir ("flood-{0}-{1}.cmd" -f $app, $run)
    Remove-Item $result, $cmd -ErrorAction SilentlyContinue
    Set-Content -Path $cmd -Encoding ascii -Value @(
        ('"{0}" {1} "{2}"' -f $runner, $MB, $result),
        # Keep the pane alive after the flood so the drain can be measured and the window closed.
        'timeout /t 300 >nul'
    )
    return @{ Cmd = $cmd; Result = $result }
}

function Get-Launch([string]$app, [string]$mode, [int]$run) {
    # The layout passes start from the same single-pane window as "startup", with the same
    # -Command, and add the tabs or panes on top of it.
    if ($mode -in @('startup', 'tabs', 'split')) {
        $layout = $mode -ne 'startup'
        if ($DefaultShell -and -not $layout) {
            switch ($app) {
                # Gui only gets the maximize key; the shell is the user's default.
                'gui'  { return @{ Exe = $GuiExe;  Args = ('--config-file="{0}"' -f $guiMaximizeConfig) } }
                'wt'   { return @{ Exe = $WtExe;   Args = '-w new -M' } }
                'wez'  { return @{ Exe = $WezExe;  Args = 'start --always-new-process' } }
                'otty' { return @{ Exe = $OttyExe; Args = 'open' } }
                'rex'  { return @{ Exe = $RexExe;  Args = ('--new-session --cwd "{0}"' -f $workDir) } }
                'kero' { return @{ Exe = $KeroExe; Args = $null } }
            }
        }
        switch ($app) {
            # --no-session-save: a measured window must not replace the saved session. The
            # config file is what makes the window maximized and the tabs that follow run
            # -Command as well.
            'gui' {
                if ($layout) {
                    return @{ Exe = $GuiExe
                        Args = ('--no-session-save --config-file="{0}" -e "{1}"' -f $guiLayoutConfig, $Command) }
                }
                return @{ Exe = $GuiExe
                    Args = ('--config-file="{0}" -e "{1}"' -f $guiMaximizeConfig, $Command) }
            }
            # -M opens the window maximized; -w new keeps it out of the user's windows.
            'wt'   { return @{ Exe = $WtExe;   Args = ('-w new -M {0}' -f $Command) } }
            # The wrapper config points default_prog at -Command, so the tabs and splits the
            # chords open run it too; --always-new-process keeps the run out of any wezterm
            # the user already has open.
            'wez'  { return @{ Exe = $WezExe
                Args = ('--config-file="{0}" start --always-new-process -- {1}' -f $wezLayoutConfig, $Command) } }
            'otty' { return @{ Exe = $OttyExe; Args = 'open' } }
            # A fresh session per run: its first block runs Rex's own shell, the tabs and
            # splits the layout pass adds run -Command through the CLI.
            'rex'  { return @{ Exe = $RexExe; Args = ('--new-session --cwd "{0}"' -f $workDir) } }
            # The app itself; the session with -Command is opened right after the window
            # (a Kero session is created by the CLI, not by the first pane).
            'kero' { return @{ Exe = $KeroExe; Args = $null } }
        }
    }

    if ($app -eq 'otty') {
        # otty restores its own session (and ignores --command while doing so), so the flood
        # runs in the restored pane. That pane's shell comes from the saved session and is
        # not known here, so the pasted line is an unquoted .cmd path: the one spelling bash,
        # PowerShell and cmd.exe all execute. The path is space-free because the emitter
        # copy lives in %TEMP%\gui-perf-emitter.
        $flood = New-Flood $app $run
        $cmd = $flood.Cmd -replace [regex]::Escape([string][char]92), '/'
        return @{
            Exe = $OttyExe
            Args = 'open'
            Flood = @{ Command = $cmd; Result = $flood.Result }
        }
    }

    # WezTerm and Rex have no switch that runs a command in the window they open (wezterm's
    # mux CLI cannot reach a GUI started with --always-new-process, and Rex's session shell is
    # its own), so their flood is typed into the prompt once the window is maximized.
    if ($app -eq 'wez') {
        $result = Join-Path $workDir ("result-wez-{0}.txt" -f $run)
        Remove-Item $result -ErrorAction SilentlyContinue
        return @{
            Exe = $WezExe
            Args = ('--config-file="{0}" start --always-new-process -- cmd /k' -f $wezLayoutConfig)
            Flood = @{ Command = ('"{0}" {1} "{2}"' -f $runner, $MB, $result); Result = $result }
        }
    }
    if ($app -eq 'rex') {
        $result = Join-Path $workDir ("result-rex-{0}.txt" -f $run)
        Remove-Item $result -ErrorAction SilentlyContinue
        return @{
            Exe = $RexExe
            Args = ('--new-session --cwd "{0}"' -f $workDir)
            Flood = @{ Command = ('"{0}" {1} "{2}"' -f $runner, $MB, $result); Result = $result }
        }
    }
    if ($app -eq 'kero') {
        # The measured window shows a session of our own; the flood is typed into its shell
        # once the window is maximized. An unquoted .cmd path is the one spelling cmd,
        # PowerShell and bash all execute.
        $flood = New-Flood $app $run
        $cmd = $flood.Cmd -replace [regex]::Escape([string][char]92), '/'
        return @{
            Exe = $KeroExe
            Args = $null
            Flood = @{ Command = $cmd; Result = $flood.Result }
        }
    }

    $flood = New-Flood $app $run
    switch ($app) {
        'gui' { return @{ Exe = $GuiExe; Args = ('--config-file="{0}" -e "cmd /c {1}"' -f $guiMaximizeConfig, $flood.Cmd); Flood = @{ Result = $flood.Result } } }
        'wt'  { return @{ Exe = $WtExe;  Args = ('-w new -M cmd /c "{0}"' -f $flood.Cmd); Flood = @{ Result = $flood.Result } } }
    }
}

function Wait-Flood($flood, $term, [int]$timeoutSeconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $timeoutSeconds) {
        if ($term) {
            $term.Refresh()
            if (-not $term.HasExited -and $term.PrivateMemorySize64 -gt $script:peakBytes) {
                $script:peakBytes = $term.PrivateMemorySize64
            }
        }
        if (Test-Path $flood.Result) {
            $line = (Get-Content $flood.Result -Raw).Trim() -split '\s+'
            if ($line.Count -ge 2) {
                return @{ Ms = [double]$line[0]; Bytes = [double]$line[1] }
            }
        }
        Start-Sleep -Milliseconds 50
    }
    return $null
}

function Start-Flood([string]$app, $launch, [IntPtr]$window, $term, [string]$session) {
    # Rex and Kero take the line over their CLI: rex send / kero send type it into the
    # session's focused pane, and the enter flag runs it.
    if ($app -eq 'rex') {
        if (-not $session) { return $null }
        & $RexCli @('send', '-s', $session, ($launch.Flood.Command + "`r")) | Out-Null
        return Wait-Flood $launch.Flood $term 180
    }
    if ($app -eq 'kero') {
        if (-not $session) { return $null }
        & $KeroExe @('send', $session, $launch.Flood.Command, '--enter') | Out-Null
        return Wait-Flood $launch.Flood $term 180
    }

    # WezTerm pastes the line into the shell it opened (Ctrl+Shift+V is its default paste).
    if ($app -eq 'wez') {
        Start-Sleep -Milliseconds 1500
        Set-Clipboard -Value $launch.Flood.Command
        $Win::Focus($window)
        Start-Sleep -Milliseconds 400
        $Win::PasteCtrlShift()
        Start-Sleep -Milliseconds 500
        $Win::Enter()
        return Wait-Flood $launch.Flood $term 180
    }

    if ($app -ne 'otty') { return $null }

    Start-Sleep -Milliseconds 3000
    Set-Clipboard -Value $launch.Flood.Command
    $Win::Focus($window)
    Start-Sleep -Milliseconds 400
    $Win::PasteShift()
    Start-Sleep -Milliseconds 500
    $Win::Enter()
    $result = Wait-Flood $launch.Flood $term 8
    if ($result) { return $result }

    Set-Clipboard -Value $launch.Flood.Command
    $Win::Focus($window)
    Start-Sleep -Milliseconds 300
    $Win::PasteCtrl()
    Start-Sleep -Milliseconds 300
    $Win::Enter()
    return Wait-Flood $launch.Flood $term 8
}

# ---------------- runs ----------------

$rows = @()
foreach ($app in $Terminal) {
    if ($app -eq 'otty') {
        $running = Get-Process -Name otty -ErrorAction SilentlyContinue
        if ($running) {
            Write-Warning 'otty is already running; close it to measure otty (single instance)'
            continue
        }
        # otty restores its own session and ignores --command, so the emit flood is pasted
        # into the restored pane as an unquoted .cmd path (one spelling every shell accepts).
        # This used to require -OttyPaste; the switch is kept for existing command lines.
    }

    for ($i = 1; $i -le $Runs; $i++) {
        # The sessions that exist before the launch tell the ones this run opens apart.
        $rexSessionsBefore = @()
        if ($app -eq 'rex') { $rexSessionsBefore = Get-RexSessions }
        $keroSessionsBefore = @()
        if ($app -eq 'kero') { $keroSessionsBefore = @(Get-KeroSessions | ForEach-Object { $_.id }) }
        $launch = Get-Launch $app $Mode $i
        $before = $Win::Visible()
        $process = if ($launch.Args) {
            Start-Process -FilePath $launch.Exe -ArgumentList $launch.Args -PassThru
        } else {
            Start-Process -FilePath $launch.Exe -PassThru
        }

        $found = Wait-Window $before $processFor[$app] 30
        if (-not $found) {
            Write-Warning ("{0} run {1}: no window appeared" -f $app, $i)
            if ($process -and -not $process.HasExited -and -not $protected.ContainsKey($process.Id)) {
                Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
            }
            continue
        }
        if ($protected.ContainsKey($found.Pid)) {
            # Kero is single-instance: `kero` passes the launch to the running app, so the new
            # window is owned by a process that was already here. Keep it -- Close-Terminal
            # only sends WM_CLOSE to the window, never kills that process -- and warn when
            # other windows share the counters we are about to measure.
            if ($app -ne 'kero') {
                Write-Warning ("{0} run {1}: window belongs to a process that was already running" -f $app, $i)
                Close-Terminal $found.Handle $found.Pid $process
                continue
            }
            $oldWindows = Get-OldWindowsOf $found.Pid $before
            if ($oldWindows -gt 0) {
                Write-Warning ("{0} run {1}: {2} older Kero window(s) share this process; CPU and memory include them" -f $app, $i, $oldWindows)
            }
        }

        $window = $found.Handle
        $term = Get-Process -Id $found.Pid -ErrorAction SilentlyContinue
        if (-not $term) { continue }

        # A Rex client shows the session it opened, but the session exists only server-side:
        # its id is what the layout and flood passes drive, and what cleanup kills.
        $rexSession = $null
        if ($app -eq 'rex') {
            $rexSession = Get-RexSession $rexSessionsBefore
            if (-not $rexSession) {
                Write-Warning ("{0} run {1}: no new rex session" -f $app, $i)
                Close-Terminal $window $found.Pid $process
                continue
            }
        }

        # A Kero window shows whatever session is focused, so the pass opens one of its own
        # (with -Command, or the default shell under -DefaultShell) and closes it afterwards.
        $keroSession = $null
        if ($app -eq 'kero') {
            $keroWords = $null
            if (-not ($DefaultShell -and $Mode -eq 'startup')) { $keroWords = $Command -split '\s+' }
            $keroSession = Start-KeroSession $keroWords
            if (-not $keroSession) {
                Write-Warning ("{0} run {1}: no new kero session" -f $app, $i)
                Close-KeroSessions $keroSessionsBefore
                Close-Terminal $window $found.Pid $process
                continue
            }
        }
        # The id the daemon-backed terminals drive (rex: session, kero: session); the rest
        # have no server-side session to name.
        $session = if ($app -eq 'rex') { $rexSession } else { $keroSession }

        # otty's restored window replaces the scratch one it shows first; everything below
        # (maximize, typing, layout chords) has to act on the window in front.
        if ($app -eq 'otty') { $window = Find-OttyWindow $found.Pid $window }

        if ($Mode -eq 'startup') {
            $Win::Focus($window)
            $null = Enter-Maximized $app $window
            Start-Sleep -Milliseconds 2500
            $term.Refresh()
            $cpu0 = $term.TotalProcessorTime
            Start-Sleep -Seconds $IdleSeconds
            $term.Refresh()
            $cpu1 = $term.TotalProcessorTime
            $rows += [pscustomobject]@{
                terminal = $app
                run      = $i
                window   = $found.Seconds
                idleCpu  = [math]::Round(100.0 * ($cpu1 - $cpu0).TotalSeconds / $IdleSeconds, 2)
                private  = [math]::Round($term.PrivateMemorySize64 / 1MB, 1)
            }
            Write-Host ("{0} {1}: window {2}s idle {3}% private {4} MB" -f $app, $i, $found.Seconds,
                $rows[-1].idleCpu, $rows[-1].private)
            Clear-Sessions $app $rexSession $keroSessionsBefore
            Close-Terminal $window $found.Pid $process
            Start-Sleep -Milliseconds 800
            continue
        }

        if ($Mode -in @('tabs', 'split')) {
            # otty reopens its saved session, so the window the layout is built in may already
            # hold tabs and panes: they count towards -Tabs and are closed again afterwards.
            $ottyTabs = @()
            $ottyPanes = @()
            if ($app -eq 'otty') {
                $ottyTabs = Get-OttyIds 'tab'
                $ottyPanes = Get-OttyIds 'pane'
            }

            # One tab already exists, so a split leaves -Splits + 1 panes in it, while -Tabs is
            # the total the window should end up with.
            $extra = if ($Mode -eq 'tabs') {
                if ($app -eq 'otty') { [math]::Max(0, $Tabs - $ottyTabs.Count) } else { $Tabs - 1 }
            }
            else { $Splits }
            $want = if ($Mode -eq 'tabs') { $Tabs } else { $Splits + 1 }

            # The first prompt and the first frame have to be done before the layout starts: a
            # chord (or otty's IPC call) that arrives during start-up is dropped, and the empty
            # window's footprint is the baseline the additions are measured against.
            $Win::Focus($window)
            $null = Enter-Maximized $app $window
            Wait-Quiet $term
            $term.Refresh()
            $baseMb = [math]::Round($term.PrivateMemorySize64 / 1MB, 1)
            # otty reopens its saved session, so the window may already hold a shell that the
            # layout did not start; the count the layout is checked against is relative to it.
            # Rex's and Kero's shells live in their daemon, so their panes are counted instead.
            $baseShells = if ($app -eq 'rex') { Measure-RexBlocks $session }
                elseif ($app -eq 'kero') { Measure-KeroPanes $keroSessionsBefore }
                else { Measure-Shells $term.Id }

            Set-Layout $app $Mode $window $extra $session

            # Some terminals restore their own window when they open a tab or pane. The
            # footprint and idle CPU below are of the maximized grid, so put it back before
            # sampling them; Focus itself only restores a minimized window now.
            $null = Enter-Maximized $app $window

            # Every new tab or pane starts a shell, so the process tree (or the daemon's
            # pane list) is where a lost chord or a refused IPC call shows up.
            $shellWatch = [Diagnostics.Stopwatch]::StartNew()
            $shells = 0
            while ($shellWatch.Elapsed.TotalSeconds -lt 20) {
                $shells = if ($app -eq 'rex') { Measure-RexBlocks $session }
                    elseif ($app -eq 'kero') { Measure-KeroPanes $keroSessionsBefore }
                    else { Measure-Shells $term.Id }
                if ($shells -ge $baseShells + $extra) { break }
                Start-Sleep -Milliseconds 250
            }

            Wait-Quiet $term
            $term.Refresh()
            $cpu0 = $term.TotalProcessorTime
            Start-Sleep -Seconds $IdleSeconds
            $term.Refresh()
            $privateMb = [math]::Round($term.PrivateMemorySize64 / 1MB, 1)
            $rows += [pscustomobject]@{
                terminal = $app
                run      = $i
                layout   = $Mode
                panes    = $want
                shells   = $shells
                baseShells = $baseShells
                baseMb   = $baseMb
                private  = $privateMb
                addedMb  = [math]::Round(($privateMb - $baseMb) / [math]::Max($extra, 1), 1)
                idleCpu  = [math]::Round(100.0 * ($term.TotalProcessorTime - $cpu0).TotalSeconds /
                    $IdleSeconds, 2)
            }
            if ($shells -lt $baseShells + $extra) {
                Write-Warning ("{0} run {1}: {2} new shells for {3} panes" -f $app, $i,
                    ($shells - $baseShells), $extra)
            }
            Write-Host ("{0} {1}: {2} private {3} MB (+{4} MB each), idle {5}%" -f $app, $i,
                $Mode, $rows[-1].private, $rows[-1].addedMb, $rows[-1].idleCpu)
            if ($app -eq 'otty') { Clear-OttyLayout $Mode $ottyTabs $ottyPanes }
            Clear-Sessions $app $rexSession $keroSessionsBefore
            Close-Terminal $window $found.Pid $process
            Start-Sleep -Milliseconds 800
            continue
        }

        # Foreground: a background window is composited (and processed) at a throttled rate.
        # Fullscreen first: the rect below is the measured grid, and for wez/rex the flood
        # only starts afterwards.
        $Win::Focus($window)
        $null = Enter-Maximized $app $window
        Start-Sleep -Milliseconds 300
        $rect = New-Object WinPerf3+RECT
        $Win::GetWindowRect($window, [ref]$rect) | Out-Null
        $term.Refresh()
        $cpu0 = $term.TotalProcessorTime
        $script:peakBytes = 0

        $flood = Start-Flood $app $launch $window $term $session
        if (-not $flood) { $flood = Wait-Flood $launch.Flood $term 180 }
        if (-not $flood) {
            Write-Warning ("{0} run {1}: no flood result" -f $app, $i)
            Clear-Sessions $app $rexSession $keroSessionsBefore
            Close-Terminal $window $found.Pid $process
            continue
        }

        # The emitter returns as soon as the pipe takes the last byte; wait until the terminal
        # has drained and painted the backlog (CPU flat for three samples).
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
            if ($term.PrivateMemorySize64 -gt $script:peakBytes) { $script:peakBytes = $term.PrivateMemorySize64 }
        }

        $seconds = $flood.Ms / 1000.0
        $rows += [pscustomobject]@{
            terminal = $app
            run      = $i
            size     = ('{0}x{1}' -f ($rect.R - $rect.L), ($rect.B - $rect.T))
            mbps     = [math]::Round(($flood.Bytes / 1MB) / $seconds, 1)
            cpuS     = [math]::Round(($last - $cpu0).TotalSeconds, 2)
            drainS   = [math]::Round($settle.Elapsed.TotalSeconds, 2)
            endToEnd = [math]::Round($seconds + $settle.Elapsed.TotalSeconds, 2)
            peakMB   = [math]::Round($script:peakBytes / 1MB, 1)
        }
        Write-Host ("{0} {1}: {2} MB/s, cpu {3}s, drain {4}s" -f $app, $i, $rows[-1].mbps,
            $rows[-1].cpuS, $rows[-1].drainS)
        Clear-Sessions $app $rexSession $keroSessionsBefore
        Close-Terminal $window $found.Pid $process
        Start-Sleep -Milliseconds 800
    }
}

# Hand the terminals their user-facing state back: Rex rewrites the last session, the recent
# folders and the window geometry of every client it opens, so a measured run would otherwise
# become what the user sees next time. A server this script had to start is stopped again.
if ($Terminal -contains 'rex') {
    foreach ($name in $rexState.Keys) {
        [IO.File]::WriteAllBytes((Join-Path $rexStateDir $name), $rexState[$name])
    }
    if (-not $rexServerWasRunning) { & $RexCli server stop *> $null }
}
# Same for Kero's kerod: a run that had to start it stops it again.
if ($Terminal -contains 'kero' -and -not $kerodWasRunning) {
    Get-CimInstance Win32_Process -Filter "Name='Kero.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match '__kerod' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
if ($rows.Count -eq 0) { Write-Warning 'no measurements'; exit 1 }
# Column headers carry their unit; a percentage says so with "%". The row properties keep
# their plain names so the per-run lines and any later summary read the same fields.
$format = switch ($Mode) {
    'startup' {
        @('terminal', 'run',
            @{ Label = 'window (s)'; Expression = 'window' },
            @{ Label = 'idleCpu (%)'; Expression = 'idleCpu' },
            @{ Label = 'private (MB)'; Expression = 'private' })
    }
    { $_ -in 'tabs', 'split' } {
        @('terminal', 'run', 'layout', 'panes', 'shells', 'baseShells',
            @{ Label = 'baseMb (MB)'; Expression = 'baseMb' },
            @{ Label = 'private (MB)'; Expression = 'private' },
            @{ Label = 'addedMb (MB)'; Expression = 'addedMb' },
            @{ Label = 'idleCpu (%)'; Expression = 'idleCpu' })
    }
    default {
        @('terminal', 'run', 'size',
            @{ Label = 'mbps (MB/s)'; Expression = 'mbps' },
            @{ Label = 'cpuS (s)'; Expression = 'cpuS' },
            @{ Label = 'drainS (s)'; Expression = 'drainS' },
            @{ Label = 'endToEnd (s)'; Expression = 'endToEnd' },
            @{ Label = 'peakMB (MB)'; Expression = 'peakMB' })
    }
}
$rows | Sort-Object terminal, run | Format-Table -AutoSize -Property $format | Out-String | Write-Host
