using System;

namespace Gui.Term;

/// <summary>
/// Host-provided OS appearance probe used when "window-theme = system". The composition root
/// installs the platform implementation before loading the config; the default keeps the
/// pure core usable without a window.
/// </summary>
public static class SystemAppearance
{
    public static Func<bool> UsesLightTheme { get; set; } = static () => true;
}
