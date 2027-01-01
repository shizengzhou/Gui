<#
.SYNOPSIS
    Enter dismisses the config-problems dialog.

.DESCRIPTION
    A config file with a line the loader cannot use opens a ContentDialog whose default button
    is "Ignore". The window-level PreviewKeyDown handler treated Enter as terminal input and
    marked it handled, so the default button never saw the key: the dialog stayed up and the
    shell behind it got a newline instead.

    This starts a window on a config with one unknown key, waits for the real dialog through
    UI Automation, sends Enter with SendInput and checks the dialog goes away while the window
    stays. Exit code 0 when Enter dismisses it, 1 otherwise.

.EXAMPLE
    ./tests/config-dialog-enter.ps1

.EXAMPLE
    ./tests/config-dialog-enter.ps1 -Exe 'D:\Programs\Gui\Gui.exe'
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
    $Exe = Join-Path $repo 'windows/Gui/bin/x64/Debug/net10.0-windows10.0.19041.0/win-x64/Gui.exe'
}
if (-not (Test-Path $Exe)) {
    throw "Gui.exe not found at $Exe; build it or pass -Exe"
}

$others = @(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($Exe)) -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path -ne $Exe })
if ($others.Count -gt 0) {
    throw "another Gui is running (PID $($others.Id -join ', ')); close it first"
}

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
if (-not ('ConfigDialogNative' -as [type])) {
Add-Type @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class ConfigDialogNative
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
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint from, uint to, bool attach);

    // Windows only lets the foreground thread change the foreground window; the launcher is a
    // separate process, so borrow the GUI thread to make the window and its dialog the ones
    // SendInput's keys go to.
    public static void Focus(IntPtr hwnd)
    {
        uint guiThread = GetWindowThreadProcessId(hwnd, out _);
        uint myThread = GetCurrentThreadId();
        bool attached = guiThread != 0 && guiThread != myThread && AttachThreadInput(myThread, guiThread, true);
        SetForegroundWindow(hwnd);
        if (attached) AttachThreadInput(myThread, guiThread, false);
    }

    [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    // The union must be as large as MOUSEINPUT (32 bytes on x64): SendInput checks cbSize and
    // silently drops the event if INPUT is only the size of KEYBDINPUT.
    [StructLayout(LayoutKind.Explicit)] public struct INPUTUNION { [FieldOffset(0)] public KEYBDINPUT ki; [FieldOffset(0)] public MOUSEINPUT mi; }
    [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public INPUTUNION u; }

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint count, INPUT[] inputs, int size);

    public static uint Key(byte vk, bool up)
    {
        var input = new INPUT { type = 1 };
        input.u.ki.wVk = vk;
        input.u.ki.dwFlags = up ? 2u : 0u;
        return SendInput(1, new[] { input }, Marshal.SizeOf(typeof(INPUT)) );
    }
}
'@
}

$work = Join-Path $env:TEMP ('gui-configdialog-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$tempDir = Join-Path $work 'temp'
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

# "background-blur" is not an option this build takes, so the loader reports it and the
# window opens the notice. Same shape as a stale line in a real config.
$config = Join-Path $work 'config'
Set-Content -Path $config -Encoding utf8 -Value @(
    'language = en',
    'window-save-state = never',
    'background-blur = 5'
)

# The XAML content lives in a child window of the top-level one, so the element with the most
# descendants is the one to search.
function Get-ContentWindow([IntPtr]$Handle) {
    $best = $Handle
    $bestCount = 0
    foreach ($candidate in @($Handle) + [ConfigDialogNative]::Children($Handle)) {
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

function Get-Button([IntPtr]$Handle, [string]$Name) {
    foreach ($element in (Get-Root $Handle).FindAll([System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition)) {
        try {
            $current = $element.Current
            if ($current.ControlType -ne [System.Windows.Automation.ControlType]::Button) { continue }
            if ($current.Name -ne $Name) { continue }
            return $element
        } catch { }
    }
    return $null
}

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

[ConfigDialogNative]::Focus($hwnd)

$failed = $false
try {
    $ignore = Wait-Until 10000 { Get-Button $hwnd 'Ignore' }
    if (-not $ignore) { throw 'the config-problems dialog never appeared' }

    # Enter must hit the dialog's default button, not the terminal underneath it.
    [ConfigDialogNative]::Focus($hwnd)
    $ignore.SetFocus()
    $down = [ConfigDialogNative]::Key(0x0D, $false)
    Start-Sleep -Milliseconds 60
    $up = [ConfigDialogNative]::Key(0x0D, $true)
    if ($down -ne 1 -or $up -ne 1) {
        throw "SendInput could not deliver Enter (down=$down up=$up); the check cannot run"
    }

    $dismissed = Wait-Until 8000 { if (-not (Get-Button $hwnd 'Ignore')) { $true } }
    if (-not $dismissed) {
        # Diagnostic: does the button respond at all? That separates "Enter never arrived"
        # from "the dialog ignores Enter".
        $still = Get-Button $hwnd 'Ignore'
        if ($still) {
            $still.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
            $afterInvoke = Wait-Until 5000 { if (-not (Get-Button $hwnd 'Ignore')) { $true } }
            Write-Host "diagnostic: InvokePattern dismissed the dialog=$($null -ne $afterInvoke)"
        }
        throw 'Enter did not dismiss the config-problems dialog'
    }

    if ($process.HasExited) { throw 'the window closed with the dialog; it should have stayed' }
    Write-Host 'PASS: Enter dismisses the config-problems dialog and leaves the window open'
} catch {
    Write-Host "FAIL: $($_.Exception.Message)"
    $failed = $true
} finally {
    if (-not $process.HasExited) {
        Stop-Process -Id $process.Id -Force
        $null = $process.WaitForExit(5000)
    }
}

if (Test-Path $log) {
    $errors = @(Get-Content $log | Where-Object { $_ -match '^\S+ \S+ ERROR\b' })
    if ($errors.Count -gt 0) {
        Write-Host 'log errors:'
        $errors | Select-Object -First 8 | ForEach-Object { Write-Host ('  ' + $_) }
        $failed = $true
    }
}

if (-not $failed) {
    if (-not $KeepArtifacts) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
    exit 0
}
Write-Host "FAIL: artifacts in $work"
exit 1
