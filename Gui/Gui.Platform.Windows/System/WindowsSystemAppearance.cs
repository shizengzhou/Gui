namespace Gui.Term;

/// <summary>Reads Windows' app light/dark appearance setting from the registry.</summary>
internal sealed class WindowsSystemAppearance : ISystemAppearance
{
    public bool UsesLightTheme => WindowsSystemTheme.UsesLightTheme();
}
