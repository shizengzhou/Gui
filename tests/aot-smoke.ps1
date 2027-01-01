<#
.SYNOPSIS
    Smoke-tests a Native AOT publish: payload hygiene, the AOT CLI, and the window chrome
    regressions that only the AOT build ever showed.

.DESCRIPTION
    The problems this guards against were all AOT-only and none of them are reachable from the
    headless test projects:

      payload      WindowsAppSdkSelfContained extracts the framework MSIX; the AI/ML payload
                   (onnxruntime, DirectML, Microsoft.Windows.AI.*) must be filtered out again
                   by DropWindowsAppSdkAiPayload. This fails when that filter breaks.
      AOT CLI      bin/gui.exe is published with Native AOT too. A self-contained single-file
                   build silently comes back when the publish arguments regress (13 MB instead
                   of 4 MB), and a missing CLI breaks +list-themes and the Panes' PATH entry.
      title bar    The presenter cannot be cast to OverlappedPresenter in the AOT publish
                   (WinRT reports the base type), so the window style is what removes the
                   system title bar. A window that still draws it reports ~35 DIP of
                   non-client area.
      menu         The custom header's main menu must open; the inside of the window is
                   XAML, so a broken input path shows up as an empty flyout.
      caption      Maximize/Restore are Win32 calls in this build (the presenter calls are
                   inert), so the caption buttons are clicked here.
      theme list   The theme picker is a hand-built row list. A regression to runtime XAML
                   bindings or to a virtualized ListView leaves the names out (the rows show
                   only their checkmarks) without failing any other test.

    The app starts with a scratch config (language = en, window-save-state = never) so the
    UI Automation names are stable and the user's own config and saved session stay untouched.
    UI Automation finds the controls; mouse and keyboard input go through SendInput because a
    synthetic SetCursorPos move does not raise PointerMoved in this window.

.EXAMPLE
    ./tests/aot-smoke.ps1

.EXAMPLE
    ./tests/aot-smoke.ps1 -Exe 'windows/Gui/bin/Release/net10.0-windows10.0.19041.0/win-x64/publish/Gui.exe'

.EXAMPLE
    ./tests/aot-smoke.ps1 -SkipUi      # payload and CLI only, no window

Exit code 0 when every check passes, 1 otherwise.
#>
[CmdletBinding()]
param(
    [string]$Exe = '',
    [int]$TimeoutSeconds = 25,
    [switch]$SkipUi,
    [switch]$KeepArtifacts
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($Exe)) {
    $Exe = Join-Path $repo 'windows/Gui/bin/Release/net10.0-windows10.0.19041.0/win-x64/publish/Gui.exe'
}
if (-not (Test-Path $Exe)) {
    throw "Gui.exe not found at $Exe; run the AOT publish first or pass -Exe"
}

$Exe = (Resolve-Path $Exe).Path
$publish = Split-Path -Parent $Exe
$results = @()
$scratch = Join-Path $env:TEMP ('gui-aot-smoke-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$process = $null

function Check([string]$name, [scriptblock]$body) {
    try {
        & $body
        $script:results += [pscustomobject]@{ Name = $name; Ok = $true; Detail = '' }
        Write-Host ("  PASS  {0}" -f $name) -ForegroundColor Green
    } catch {
        $script:results += [pscustomobject]@{ Name = $name; Ok = $false; Detail = $_.Exception.Message }
        Write-Host ("  FAIL  {0}: {1}" -f $name, $_.Exception.Message) -ForegroundColor Red
    }
}

function Fail([string]$message) { throw $message }

# ---------------- payload ----------------

Write-Host "AOT payload $publish" -ForegroundColor Cyan

Check 'payload carries no Windows AI files' {
    $ai = @(Get-ChildItem $publish -Recurse -File | Where-Object {
        $_.Name -like 'Microsoft.Windows.AI*' -or $_.Name -like 'onnxruntime*' -or $_.Name -like 'DirectML*'
    })
    if ($ai.Count -gt 0) { Fail "found $($ai[0].Name)" }
}

Check 'CLI is a native AOT binary' {
    if (-not (Test-Path (Join-Path $publish 'bin/gui.exe'))) { Fail 'bin/gui.exe is missing' }
    if (Test-Path (Join-Path $publish 'bin/gui-cli.dll')) {
        # Native AOT links the CLI into the exe; a managed assembly next to it means the
        # publish fell back to the self-contained single-file build.
        Fail 'bin/gui-cli.dll is present; the CLI was not published with Native AOT'
    }
}

$cli = Join-Path $publish 'bin/gui.exe'

Check 'AOT CLI reports its version' {
    $out = @(& $cli +version)
    if ($LASTEXITCODE -ne 0) { Fail "+version exited $LASTEXITCODE" }
    if (($out -join "`n") -notmatch '^gui \S+') { Fail "unexpected output: $($out -join ' ')" }
}

Check 'AOT CLI lists themes' {
    $count = @(& $cli +list-themes | Where-Object { $_ }).Count
    if ($LASTEXITCODE -ne 0) { Fail "+list-themes exited $LASTEXITCODE" }
    if ($count -lt 10) { Fail "only $count theme rows" }
}

Check 'AOT CLI lists fonts' {
    $count = @(& $cli +list-fonts | Where-Object { $_ }).Count
    if ($LASTEXITCODE -ne 0) { Fail "+list-fonts exited $LASTEXITCODE" }
    if ($count -lt 1) { Fail 'no font rows' }
}

Check 'AOT CLI lists keybinds' {
    $count = @(& $cli +list-keybinds | Where-Object { $_ }).Count
    if ($LASTEXITCODE -ne 0) { Fail "+list-keybinds exited $LASTEXITCODE" }
    if ($count -lt 1) { Fail 'no keybind rows' }
}

if ($SkipUi) {
    Write-Host 'UI checks skipped (-SkipUi)' -ForegroundColor Yellow
} else {
    # ---------------- window helpers ----------------

    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;

public static class AotSmokeNative
{
    public delegate bool EnumProc(IntPtr hwnd, IntPtr param);

    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr param);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr hwnd, StringBuilder text, int max);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd, out RECT rect);
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int command);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

    [StructLayout(LayoutKind.Explicit)]
    public struct INPUTUNION { [FieldOffset(0)] public KEYBDINPUT ki; [FieldOffset(0)] public MOUSEINPUT mi; }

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

    public static void Key(byte vk, bool up)
    {
        var input = new INPUT { type = 1 };
        input.u.ki.wVk = vk;
        input.u.ki.dwFlags = up ? 2u : 0u;
        SendInput(1, new[] { input }, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void Unicode(string text)
    {
        foreach (char c in text)
        {
            var down = new INPUT { type = 1 };
            down.u.ki.wScan = c;
            down.u.ki.dwFlags = 4; // UNICODE
            SendInput(1, new[] { down }, Marshal.SizeOf(typeof(INPUT)));
            var up = new INPUT { type = 1 };
            up.u.ki.wScan = c;
            up.u.ki.dwFlags = 4 | 2;
            SendInput(1, new[] { up }, Marshal.SizeOf(typeof(INPUT)));
        }
    }

    [DllImport("user32.dll")] private static extern int GetSystemMetrics(int index);
}
"@

    function Find-Window([int]$processId) {
        $script:found = [IntPtr]::Zero
        $script:best = 0
        $callback = [AotSmokeNative+EnumProc]{
            param($hwnd, $param)
            $owner = 0
            [void][AotSmokeNative]::GetWindowThreadProcessId($hwnd, [ref]$owner)
            if ($owner -eq $processId -and [AotSmokeNative]::IsWindowVisible($hwnd)) {
                $text = New-Object System.Text.StringBuilder 256
                [void][AotSmokeNative]::GetWindowTextW($hwnd, $text, 256)
                $rect = New-Object AotSmokeNative+RECT
                [void][AotSmokeNative]::GetWindowRect($hwnd, [ref]$rect)
                $area = ($rect.Right - $rect.Left) * ($rect.Bottom - $rect.Top)
                if ($text.ToString() -and $area -gt $script:best) {
                    $script:best = $area
                    $script:found = $hwnd
                }
            }
            return $true
        }
        [void][AotSmokeNative]::EnumWindows($callback, [IntPtr]::Zero)
        return $script:found
    }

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

    function Wait-Until([int]$milliseconds, [scriptblock]$condition) {
        $deadline = [DateTime]::UtcNow.AddMilliseconds($milliseconds)
        while ([DateTime]::UtcNow -lt $deadline) {
            $value = & $condition
            if ($value) { return $value }
            Start-Sleep -Milliseconds 100
        }
        return $null
    }

    function Click-Element($element) {
        $rect = $element.Current.BoundingRectangle
        if ($rect.Width -le 0 -or $rect.Height -le 0) { Fail "element '$($element.Current.Name)' has no on-screen rect" }
        [AotSmokeNative]::ClickAbsolute([int]($rect.X + $rect.Width / 2), [int]($rect.Y + $rect.Height / 2))
    }

    function Send-Chord([byte[]]$keys) {
        foreach ($key in $keys) { [AotSmokeNative]::Key($key, $false); Start-Sleep -Milliseconds 40 }
        for ($i = $keys.Length - 1; $i -ge 0; $i--) { [AotSmokeNative]::Key($keys[$i], $true); Start-Sleep -Milliseconds 40 }
    }

    # ---------------- launch ----------------

    New-Item -ItemType Directory -Path $scratch -Force | Out-Null
    # English labels keep the UI Automation names stable; no saved window means a fresh
    # window every run. The default files are dropped so the user's own config is not read.
    Set-Content -Path (Join-Path $scratch 'config') -Encoding utf8 -Value @(
        'language = en',
        'window-save-state = never'
    )

    $others = @(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($Exe)) -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path -ne $Exe })
    if ($others.Count -gt 0) {
        throw "another Gui is running (PID $($others.Id -join ', ')); close it first"
    }

    $configPath = Join-Path $scratch 'config'
    $saved = @{ TEMP = $env:TEMP; TMP = $env:TMP }
    $env:TEMP = $scratch
    $env:TMP = $scratch
    try {
        $process = Start-Process -FilePath $Exe -PassThru -ArgumentList @(
            '--config-default-files=false',
            ('--config-file="{0}"' -f $configPath),
            '--window-save-state=never',
            '--no-session-save')
    } finally {
        $env:TEMP = $saved.TEMP
        $env:TMP = $saved.TMP
    }

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    $hwnd = [IntPtr]::Zero
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 200
        $process.Refresh()
        if ($process.HasExited) { Fail "Gui exited during start-up (code $($process.ExitCode))" }
        $hwnd = Find-Window $process.Id
        if ($hwnd -ne [IntPtr]::Zero) { break }
    }
    if ($hwnd -eq [IntPtr]::Zero) { Fail 'no Gui window appeared' }
    Start-Sleep -Milliseconds 800
    [void][AotSmokeNative]::SetForegroundWindow($hwnd)

    $ui = Get-UiWindow $process.Id
    if (-not $ui) { Fail 'the window has no UI Automation element' }

    # ---------------- window checks ----------------

    Check 'system title bar is gone' {
        $windowRect = New-Object AotSmokeNative+RECT
        [void][AotSmokeNative]::GetWindowRect($hwnd, [ref]$windowRect)
        $clientRect = New-Object AotSmokeNative+RECT
        [void][AotSmokeNative]::GetClientRect($hwnd, [ref]$clientRect)
        $dpi = [AotSmokeNative]::GetDpiForWindow($hwnd)
        $scale = if ($dpi -gt 0) { $dpi / 96.0 } else { 1.0 }
        $nonClient = (($windowRect.Bottom - $windowRect.Top) - ($clientRect.Bottom - $clientRect.Top)) / $scale
        if ($nonClient -ge 20) { Fail ("non-client area is {0:N1} DIP; the caption is still drawn" -f $nonClient) }
    }

    Check 'main menu opens' {
        $button = Wait-Until 3000 { Find-ElementByName $ui 'Main Menu' }
        if (-not $button) { Fail "no 'Main Menu' button" }
        Click-Element $button
        $item = Wait-Until 3000 {
            $condition = New-Object System.Windows.Automation.PropertyCondition(
                [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
                [System.Windows.Automation.ControlType]::MenuItem)
            $ui.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
        }
        if (-not $item) { Fail 'clicking the main menu produced no menu items' }
        Send-Chord @(0x1B)   # Esc closes the flyout
        Start-Sleep -Milliseconds 300
    }

    Check 'maximize and restore buttons work' {
        $maximize = Wait-Until 3000 { Find-ElementByName $ui 'Maximize' }
        if (-not $maximize) { Fail "no 'Maximize' button" }
        if ([AotSmokeNative]::IsZoomed($hwnd)) { Fail 'window already maximized before the click' }
        Click-Element $maximize
        if (-not (Wait-Until 3000 { [AotSmokeNative]::IsZoomed($hwnd) })) { Fail 'the window did not maximize' }
        $restore = Wait-Until 3000 { Find-ElementByName $ui 'Restore' }
        if (-not $restore) { Fail "no 'Restore' button after maximizing" }
        Click-Element $restore
        if (-not (Wait-Until 3000 { -not [AotSmokeNative]::IsZoomed($hwnd) })) { Fail 'the window did not restore' }
    }

    Check 'theme picker lists its rows' {
        Send-Chord @(0x11, 0x10, 0x50)   # Ctrl+Shift+P
        Start-Sleep -Milliseconds 800
        [AotSmokeNative]::Unicode('Choose Theme')
        Start-Sleep -Milliseconds 600
        [AotSmokeNative]::Key(0x0D, $false)
        [AotSmokeNative]::Key(0x0D, $true)
        $row = Wait-Until 4000 { (Find-ElementByName $ui 'Gui Dark') ?? (Find-ElementByName $ui 'Gui Light') }
        if (-not $row) { Fail 'the theme list rendered no theme names' }
        $row = $null
    }

    Check 'theme picker commits and closes' {
        [AotSmokeNative]::Key(0x0D, $false)
        [AotSmokeNative]::Key(0x0D, $true)
        $closed = Wait-Until 4000 {
            -not (Find-ElementByName $ui 'Gui Dark') -and -not (Find-ElementByName $ui 'Gui Light')
        }
        if (-not $closed) { Fail 'the theme list stayed open after Enter' }
        $process.Refresh()
        if ($process.HasExited) { Fail 'Gui exited while committing a theme' }
    }

    # ---------------- teardown ----------------

    if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
}

$failed = @($results | Where-Object { -not $_.Ok })
Write-Host ''
Write-Host ("{0}/{1} checks passed" -f ($results.Count - $failed.Count), $results.Count)
if ($KeepArtifacts -or $failed.Count -gt 0) {
    Write-Host "scratch: $scratch"
} elseif (Test-Path $scratch) {
    Remove-Item $scratch -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failed.Count -gt 0) { exit 1 }
exit 0
