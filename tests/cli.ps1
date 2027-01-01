<#
.SYNOPSIS
    The companion CLI's documented commands, driven as a process: dispatch, exit codes and
    the redirected (non-interactive) output.

.DESCRIPTION
    Only six of the fifteen Gui.Cli files compile into tests/Gui.LogicTests, so the entry
    points themselves (Program's action table, +list-themes/+list-fonts redirected output,
    +show-config's file selection) had no coverage at all. This check runs the built
    gui-cli.exe the way a shell would: every action with its output redirected, asserting
    the exit code and the text a user or a script depends on.

    The interactive browsers (+list-themes/+list-fonts without redirection) are not driven
    here; only their redirected output shape is pinned.

    Exit code 0 = pass, 1 = a command's code or output regressed.

.EXAMPLE
    ./tests/cli.ps1

.EXAMPLE
    ./tests/cli.ps1 -Exe 'C:\Program Files\Gui\bin\gui-cli.exe'
#>
[CmdletBinding()]
param(
    [string]$Exe = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $root 'windows/Gui.Cli/bin/x64/Release/net10.0-windows10.0.19041.0/win-x64/gui-cli.exe'
}
if (-not (Test-Path $Exe)) { throw "gui-cli.exe not found at $Exe; build Release x64 first." }

[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$failed = $false
function Report([bool]$ok, [string]$what) {
    if ($ok) { Write-Host "PASS: $what" }
    else { Write-Host "FAIL: $what"; $script:failed = $true }
}

# Captured stdout+stderr and the exit code, the way a script would read them.
function Invoke-Cli([string[]]$arguments) {
    $text = & $Exe @arguments 2>&1 | Out-String
    return @{ Text = $text; Code = $LASTEXITCODE }
}

$scratch = Join-Path $env:TEMP ("gui-cli-" + $PID)
try {
    New-Item -ItemType Directory -Force -Path $scratch | Out-Null
    $conf = Join-Path $scratch 'config'
    [IO.File]::WriteAllText($conf, "font-size = 14`nbackground = 282c34`n")

    $r = Invoke-Cli @()
    Report ($r.Code -eq 0 -and $r.Text.Contains('Gui command-line companion')) 'no action prints the usage'

    $r = Invoke-Cli @('+version')
    Report ($r.Code -eq 0 -and $r.Text -match 'gui \S+') '+version names the version'

    $r = Invoke-Cli @('+help')
    Report ($r.Code -eq 0 -and $r.Text.Contains('+show-config')) '+help lists the actions'

    $r = Invoke-Cli @('+bogus')
    Report ($r.Code -eq 2 -and $r.Text.Contains('unknown action')) 'an unknown action exits 2'

    $r = Invoke-Cli @('+show-config', '--config-default-files=false', "--config-file=$conf")
    Report ($r.Code -eq 0 -and $r.Text.Contains('font-size = 14') -and
        $r.Text.Contains('background = 282c34') -and -not $r.Text.Contains('font-family =')) `
        '+show-config prints exactly the named file'

    $r = Invoke-Cli @('+list-keybinds')
    Report ($r.Code -eq 0 -and $r.Text.Contains('keybind =')) '+list-keybinds prints ghostty lines'

    $r = Invoke-Cli @('+list-themes')
    Report ($r.Code -eq 0 -and $r.Text -match '\((light|dark)\)') '+list-themes prints names when redirected'

    $r = Invoke-Cli @('+list-fonts')
    Report ($r.Code -eq 0 -and $r.Text.Trim().Length -gt 0) '+list-fonts prints names when redirected'

    $r = Invoke-Cli @('+new-tab', '--bogus')
    Report ($r.Code -eq 2) '+new-tab rejects an unknown option without launching'

    if (-not $failed) { Write-Host 'PASS: the CLI commands keep their exit codes and redirected output' }
}
finally {
    Remove-Item -Recurse -Force $scratch -ErrorAction SilentlyContinue
}

if ($failed) { exit 1 }
exit 0
