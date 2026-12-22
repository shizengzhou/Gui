using Microsoft.Win32;

namespace Gui.Term;

/// <summary>Windows' app light/dark setting, used by "window-theme = system".</summary>
internal static class WindowsSystemTheme
{
    public static bool UsesLightTheme()
    {
        try
        {
            using RegistryKey? key = Registry.CurrentUser.OpenSubKey(
                @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize");
            object? value = key?.GetValue("AppsUseLightTheme");
            return value is not int number || number != 0;
        }
        catch
        {
            return true;
        }
    }
}
