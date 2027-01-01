using System;

namespace Gui.Term;

/// <summary>Theme name spellings and comparisons independent of the UI.</summary>
internal static class ThemeNames
{
    /// <summary>Compares the legacy "light"/"dark" spellings with their full names.</summary>
    public static bool Equal(string configured, string name)
    {
        static string Canonical(string value)
        {
            string key = value.Trim();
            if (key.Equals("light", StringComparison.OrdinalIgnoreCase)) return Config.LightThemeName;
            if (key.Equals("dark", StringComparison.OrdinalIgnoreCase)) return Config.DarkThemeName;
            return key;
        }
        return string.Equals(Canonical(configured), Canonical(name), StringComparison.OrdinalIgnoreCase);
    }
}
