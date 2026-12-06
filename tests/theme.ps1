param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('Light', 'Dark', '浅色', '深色')]
    [string]$Theme
)

# 1 = 浅色，0 = 深色
$light = if ($Theme -in 'Light', '浅色') { 1 } else { 0 }
$p = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
Set-ItemProperty $p AppsUseLightTheme     -Value $light -Type DWord   # 应用（含 Gui 的 window-theme = system）
Set-ItemProperty $p SystemUsesLightTheme  -Value $light -Type DWord   # 任务栏、开始菜单

# 广播 ImmersiveColorSet，让资源管理器和已运行的应用立即响应，无需重启
if (-not ('W' -as [type])) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class W {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SendMessageTimeout(IntPtr h, uint m, UIntPtr w, string l, uint f, uint t, out UIntPtr r);
}
"@
}
[UIntPtr]$r = [UIntPtr]::Zero
[W]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, "ImmersiveColorSet", 2, 100, [ref]$r) | Out-Null

"AppsUseLightTheme = $light"
