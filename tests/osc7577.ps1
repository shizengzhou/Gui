<#
.SYNOPSIS
    Exercises the Program Resume Protocol (OSC 7577) through real windows.

.DESCRIPTION
    tests/Gui.LogicTests covers the wire format, the strict parser, the scanner and the
    admission rules. This script covers what only a window shows: a program's signed report
    reaching a live pane, the record riding along in window-save-state, and a restored pane
    running it again — with "program-resume = auto", through the "ask" prompt, and through
    the "whitelist" mode (both a matching and a non-matching entry).

    The first launch runs a generated PowerShell script as the pane's command. The script
    starts a child process (the reported owner has to be a descendant of the pane's shell,
    and the shell itself cannot resume itself), signs a report with the token the pane handed
    it in OSC7577_TOKEN, and writes it to the terminal. The window is then closed so the
    session, including the record, is saved.

    The next launches restore that session from the real window-state.json, so the script
    backs the file and the session directory up first and puts them back in a finally block.
    Like tests/osc7501.ps1 it refuses to run while another Gui is open, because that instance
    would otherwise race the saved session.

    Each launch uses its own TEMP, so the logs do not mix, and the restored launches pass
    --no-session-save so the scratch session never replaces the saved one.

    Exit code 0 when the record is persisted, "auto" runs it, the "ask" prompt's Resume
    button runs it, and the whitelist admits only the listed command; 1 otherwise.

.EXAMPLE
    ./tests/osc7577.ps1

.EXAMPLE
    ./tests/osc7577.ps1 -Exe 'D:\Programs\Gui\Gui.exe' -KeepArtifacts
#>
[CmdletBinding()]
param(
    [string]$Exe = '',
    [int]$TimeoutSeconds = 25,
    [switch]$KeepArtifacts
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $repo 'Gui/Gui/bin/x64/Release/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if (-not (Test-Path $Exe)) {
    throw "Gui.exe not found at $Exe; build it or pass -Exe"
}

$exeName = [IO.Path]::GetFileNameWithoutExtension($Exe)
$others = @(Get-Process -Name $exeName -ErrorAction SilentlyContinue)
if ($others.Count -gt 0) {
    throw "another $exeName is running (PID $($others.Id -join ', ')); close it so the saved session is not raced"
}

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
# Add-Type is session-wide: a second invocation in the same PowerShell session would fail
# with "the type name 'Osc7577Window' already exists".
if (-not ('Osc7577Window' -as [type])) {
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Osc7577Window {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr l);
    public static IntPtr[] Children(IntPtr parent) {
        var list = new System.Collections.Generic.List<IntPtr>();
        EnumChildWindows(parent, (h, l) => { list.Add(h); return true; }, IntPtr.Zero);
        return list.ToArray();
    }
}
"@
}

$work = Join-Path $env:TEMP ('gui-osc7577-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$tempAutoReport = Join-Path $work 'temp-report'
$tempAutoResume = Join-Path $work 'temp-auto'
$tempAskResume = Join-Path $work 'temp-ask'
$tempWhitelistRun = Join-Path $work 'temp-whitelist'
$tempWhitelistSkip = Join-Path $work 'temp-skip'
foreach ($dir in @($tempAutoReport, $tempAutoResume, $tempAskResume, $tempWhitelistRun, $tempWhitelistSkip)) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
}

# ---------------- saved session (backed up, then put back) ----------------

$appData = [Environment]::GetFolderPath('ApplicationData')
$stateFile = Join-Path $appData 'gui\window-state.json'
$sessionDir = Join-Path $appData 'gui\session'
$backup = Join-Path $work 'backup'
New-Item -ItemType Directory -Path $backup -Force | Out-Null
if (Test-Path $stateFile) { Copy-Item $stateFile (Join-Path $backup 'window-state.json') }
if (Test-Path $sessionDir) { Copy-Item $sessionDir (Join-Path $backup 'session') -Recurse }

# ---------------- config and the reporting program ----------------

$config = Join-Path $work 'config'
function Set-Mode([string]$mode, [string[]]$commands = @()) {
    $lines = @("program-resume = $mode", 'language = en', 'confirm-close-surface = false')
    foreach ($command in $commands) { $lines += "program-resume-commands = $command" }
    [IO.File]::WriteAllText($config, (($lines -join "`r`n") + "`r`n"),
        (New-Object System.Text.UTF8Encoding $false))
}

$marker = Join-Path $work 'resumed.txt'
$report = Join-Path $work 'report.ps1'
$reportLines = @(
    '$token = $env:OSC7577_TOKEN'
    'if (-not $token) { [Console]::Out.WriteLine("NO-TOKEN"); return }'
    # UseShellExecute=false is what keeps the child a descendant of this shell; the
    # Start-Process cmdlet goes through the shell and reparents it, so the terminal would
    # rightly reject the report.
    '$info = New-Object System.Diagnostics.ProcessStartInfo "powershell.exe", "-NoProfile -Command ""Start-Sleep -Seconds 120"""'
    '$info.UseShellExecute = $false'
    '$info.CreateNoWindow = $true'
    '$child = [System.Diagnostics.Process]::Start($info)'
    '$e = [char]27'
    '$time = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()'
    ("`$argv = @('cmd.exe','/c','echo RESUMED>" + $marker + "')")
    '$encoded = ($argv | ForEach-Object { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($_)) }) -join '','''
    # ${...} around a variable keeps ":argv" from being read as a scope qualifier.
    '$body = "pid=$($child.Id):time=${time}:argv=${encoded}"'
    '$sha = [Security.Cryptography.SHA256]::Create()'
    '$hash = (($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($body + '':'' + $token))) | ForEach-Object { $_.ToString(''x2'') }) -join '''''
    '[Console]::Out.Write("$e]7577;$body`:mac=$hash$e\")'
    '[Console]::Out.Flush()'
)
# A BOM keeps Windows PowerShell from reading a path with non-ASCII characters as ANSI.
[IO.File]::WriteAllText($report, ($reportLines -join "`r`n") + "`r`n",
    (New-Object System.Text.UTF8Encoding $true))

# ---------------- launching ----------------

$savedEnv = @{ TEMP = $env:TEMP; TMP = $env:TMP; GUI_LOG = $env:GUI_LOG }
function Start-Gui([string[]]$extra, [string]$tempDir) {
    $env:TEMP = $tempDir
    $env:TMP = $tempDir
    $env:GUI_LOG = 'debug'
    try {
        return Start-Process -FilePath $Exe -PassThru -ArgumentList $extra
    } finally {
        $env:TEMP = $savedEnv.TEMP
        $env:TMP = $savedEnv.TMP
        $env:GUI_LOG = $savedEnv.GUI_LOG
    }
}

function Wait-Window($process, [double]$seconds) {
    $deadline = [DateTime]::UtcNow.AddSeconds($seconds)
    do {
        Start-Sleep -Milliseconds 150
        $process.Refresh()
    } until ($process.MainWindowHandle -ne 0 -or $process.HasExited -or [DateTime]::UtcNow -gt $deadline)
    return $process.MainWindowHandle
}

function Close-Gui($process) {
    if ($null -eq $process) { return }
    $process.Refresh()
    if ($process.HasExited) { return }
    [void]$process.CloseMainWindow()
    if (-not $process.WaitForExit(15000)) { Stop-Process -Id $process.Id -Force }
}

function Wait-LogLine([string]$path, [string]$pattern, [double]$seconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $seconds) {
        if (Test-Path $path) {
            if (@(Get-Content $path | Where-Object { $_ -match $pattern }).Count -gt 0) { return $true }
        }
        Start-Sleep -Milliseconds 200
    }
    return $false
}

function Wait-File([string]$path, [double]$seconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $seconds -and -not (Test-Path $path)) {
        Start-Sleep -Milliseconds 250
    }
    return (Test-Path $path)
}

# The command for "-e": the Windows command-line parser needs the inner quotes around the
# script path escaped, because the whole command is one argument of the app.
$command = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -NoExit -File "' + $report + '"'
$quotedCommand = '"' + $command.Replace('"', '\"') + '"'

# ---------------- UI automation ----------------

# WinUI hosts the XAML content in a child window, and the ContentDialog lives in that tree.
function Get-ContentWindow([IntPtr]$handle) {
    $best = $handle
    $bestCount = 0
    foreach ($child in [Osc7577Window]::Children($handle)) {
        try {
            $root = [System.Windows.Automation.AutomationElement]::FromHandle($child)
            if (-not $root) { continue }
            $count = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
                [System.Windows.Automation.Condition]::TrueCondition).Count
            if ($count -gt $bestCount) { $bestCount = $count; $best = $child }
        } catch {
            # A child that cannot be inspected is simply not the content window.
        }
    }
    return $best
}

function Wait-Button([IntPtr]$handle, [string]$name, [double]$seconds) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt $seconds) {
        try {
            $root = [System.Windows.Automation.AutomationElement]::FromHandle((Get-ContentWindow $handle))
            if ($root) {
                $condition = New-Object System.Windows.Automation.AndCondition(
                    (New-Object System.Windows.Automation.PropertyCondition(
                        [System.Windows.Automation.AutomationElement]::NameProperty, $name)),
                    (New-Object System.Windows.Automation.PropertyCondition(
                        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
                        [System.Windows.Automation.ControlType]::Button)))
                $found = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
                if ($found) { return $found }
            }
        } catch {
            # The content window is re-resolved on every probe, so a transient failure is fine.
        }
        Start-Sleep -Milliseconds 200
    }
    return $null
}

# ---------------- scenarios ----------------

$results = @()
$process = $null
function Add-Result([string]$scenario, [bool]$ok, [string]$detail) {
    $script:results += [pscustomobject]@{ scenario = $scenario; result = $(if ($ok) { 'ok' } else { 'FAIL' }); detail = $detail }
    Write-Host ("{0,-14} {1,-4} {2}" -f $scenario, $(if ($ok) { 'ok' } else { 'FAIL' }), $detail)
}

try {
    # 1. A signed report reaches the pane and is saved with the window.
    Set-Mode 'auto'
    $process = Start-Gui @('-e', $quotedCommand, ('--config-file=' + $config), '--config-default-files=false') $tempAutoReport
    $handle = Wait-Window $process $TimeoutSeconds
    if ($handle -eq 0) { throw 'the reporting window did not appear' }

    $log = Join-Path $tempAutoReport 'gui-startup.log'
    if (-not (Wait-LogLine $log '\[resume\]' $TimeoutSeconds)) {
        $tap = if (Test-Path $log) { (Get-Content $log | Where-Object { $_ -match '\[tap\] (in|out)' } | Select-Object -Last 6) -join ' | ' } else { '(no log)' }
        throw "the pane never accepted an OSC 7577 record; tap: $tap"
    }
    Add-Result 'report' $true 'the pane accepted the signed report'

    Close-Gui $process
    $process = $null
    if (-not (Test-Path $stateFile)) { throw 'no window-state.json after the report window closed' }
    $state = Get-Content $stateFile -Raw | ConvertFrom-Json
    $resume = $state.Windows[0].Tabs[0].Root.Pane.Resume
    if (-not $resume) { throw 'the saved session carries no resume record' }
    Add-Result 'persisted' $true (($resume.Argv | Where-Object { $_ -match 'RESUMED' }) -join '')

    # 2. "auto" runs the saved command in the restored shell.
    if (Test-Path $marker) { Remove-Item $marker -Force }
    $process = Start-Gui @(('--config-file=' + $config), '--config-default-files=false', '--no-session-save') $tempAutoResume
    $handle = Wait-Window $process $TimeoutSeconds
    if ($handle -eq 0) { throw 'the auto-restored window did not appear' }
    if (-not (Wait-File $marker $TimeoutSeconds)) { throw 'auto resume did not run the saved command' }
    if ((Get-Content $marker -Raw).Trim() -ne 'RESUMED') { throw 'the auto resume marker has the wrong content' }
    Add-Result 'auto' $true 'the saved command ran without asking'
    Close-Gui $process
    $process = $null

    # 3. "ask" shows the prompt and its Resume button runs the same record.
    Set-Mode 'ask'
    if (Test-Path $marker) { Remove-Item $marker -Force }
    $process = Start-Gui @(('--config-file=' + $config), '--config-default-files=false', '--no-session-save') $tempAskResume
    $handle = Wait-Window $process $TimeoutSeconds
    if ($handle -eq 0) { throw 'the ask-restored window did not appear' }
    $button = Wait-Button $handle 'Resume' $TimeoutSeconds
    if (-not $button) { throw 'the resume prompt never appeared' }
    $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    if (-not (Wait-File $marker $TimeoutSeconds)) { throw 'the Resume button did not run the saved command' }
    if ((Get-Content $marker -Raw).Trim() -ne 'RESUMED') { throw 'the confirmed resume marker has the wrong content' }
    Add-Result 'ask' $true 'the prompt appeared and Resume ran the record'
    Close-Gui $process
    $process = $null

    # 4. "whitelist" runs a matching command without asking.
    Set-Mode 'whitelist' @('cmd.exe /c')
    if (Test-Path $marker) { Remove-Item $marker -Force }
    $process = Start-Gui @(('--config-file=' + $config), '--config-default-files=false', '--no-session-save') $tempWhitelistRun
    $handle = Wait-Window $process $TimeoutSeconds
    if ($handle -eq 0) { throw 'the whitelist-restored window did not appear' }
    if (-not (Wait-File $marker $TimeoutSeconds)) { throw 'the whitelist did not run its matching command' }
    if ((Get-Content $marker -Raw).Trim() -ne 'RESUMED') { throw 'the whitelist marker has the wrong content' }
    Add-Result 'whitelist' $true 'a matching command ran without asking'
    Close-Gui $process
    $process = $null

    # 5. A command outside the whitelist is not resumed at all.
    Set-Mode 'whitelist' @('vim')
    if (Test-Path $marker) { Remove-Item $marker -Force }
    $process = Start-Gui @(('--config-file=' + $config), '--config-default-files=false', '--no-session-save') $tempWhitelistSkip
    $handle = Wait-Window $process $TimeoutSeconds
    if ($handle -eq 0) { throw 'the skip-restored window did not appear' }
    # Give the restore the same window the other phases had to run the command.
    Start-Sleep -Seconds 5
    if (Test-Path $marker) { throw 'a command outside the whitelist was resumed' }
    Add-Result 'whitelist-skip' $true 'a non-matching command was ignored'
    Close-Gui $process
    $process = $null
} catch {
    Add-Result 'unexpected' $false $_.Exception.Message
} finally {
    Close-Gui $process
    $env:TEMP = $savedEnv.TEMP
    $env:TMP = $savedEnv.TMP
    $env:GUI_LOG = $savedEnv.GUI_LOG

    # Put the user's session back exactly as it was before the run.
    try {
        if (Test-Path (Join-Path $backup 'window-state.json')) {
            Copy-Item (Join-Path $backup 'window-state.json') $stateFile -Force
        } else {
            Remove-Item $stateFile -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path (Join-Path $backup 'session')) {
            if (Test-Path $sessionDir) { Remove-Item $sessionDir -Recurse -Force -ErrorAction SilentlyContinue }
            Copy-Item (Join-Path $backup 'session') $sessionDir -Recurse -Force
        } else {
            Remove-Item $sessionDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    } catch {
        Write-Warning "restoring the saved session failed: $($_.Exception.Message)"
    }
}

Write-Host ''
$failed = @($results | Where-Object { $_.result -ne 'ok' }).Count

# The scratch TEMPs hold the logs this run produced; ERROR lines there mean the feature broke
# the app, not just the scenario.
foreach ($dir in @($tempAutoReport, $tempAutoResume, $tempAskResume, $tempWhitelistRun, $tempWhitelistSkip)) {
    $log = Join-Path $dir 'gui-startup.log'
    if (-not (Test-Path $log)) { continue }
    $errors = @(Get-Content $log | Where-Object { $_ -match '^\S+ \S+ ERROR\b' })
    if ($errors.Count -gt 0) {
        Write-Host "log errors in ${log}:"
        $errors | Select-Object -First 8 | ForEach-Object { Write-Host ('  ' + $_) }
        $failed++
    }
}

if ($failed -eq 0) {
    Write-Host 'PASS: the record persists and every resume mode behaves'
    if (-not $KeepArtifacts) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
    exit 0
}

Write-Host "FAIL: $failed problem(s); artifacts in $work"
exit 1
